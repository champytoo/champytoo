"""The original game on a small DOS: the LE image in Unicorn, with the services it asks for in Python.

No DOSBox and no window. Time moves only when the program looks at the clock or polls for input, so
a run is a pure function of its files and its script, and `snapshot`/`restore` branch it for free.

Listing addresses (Ghidra, tools/fn.py) are SLIDE lower than the addresses here; `Machine.at` converts.
"""
import calendar
import copy
import pickle
import struct
import sys
import time
import zlib
from pathlib import Path

from unicorn import Uc, UcError, UC_ARCH_X86, UC_MODE_32, UC_HOOK_CODE, UC_HOOK_INTR, UC_HOOK_INSN, UC_HOOK_MEM_INVALID
from unicorn.x86_const import *

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import le

ROOT = Path(__file__).resolve().parent.parent.parent
SLIDE = 0x1000000          # the image is linked across video memory, so it cannot run where it is linked
LOW_SIZE = 0x110000        # the first megabyte: BIOS data, DOS memory, the video window
PSP, ENVIRONMENT = 0x1000, 0x1200
DOS_MEMORY = 0x20000       # paragraphs handed out by DPMI 0100h
WINDOW = 0xA0000
HEAP, HEAP_SIZE = 0x4000000, 0x4000000
STACK, STACK_SIZE = 0x9000000, 0x100000
RETURN = 0x500             # a called function returns here
CALLBACK_RETURN = 0x510    # the mouse handler returns here
GDT = 0x800
CODE_SELECTOR, DATA_SELECTOR, PSP_SELECTOR, ENVIRONMENT_SELECTOR = 0x08, 0x10, 0x18, 0x20
CARRY, ZERO = 1, 0x40
SEGMENTS = (UC_X86_REG_DS, UC_X86_REG_ES, UC_X86_REG_FS, UC_X86_REG_GS)
REGISTERS = dict(eax=UC_X86_REG_EAX, ebx=UC_X86_REG_EBX, ecx=UC_X86_REG_ECX, edx=UC_X86_REG_EDX,
                 esi=UC_X86_REG_ESI, edi=UC_X86_REG_EDI, ebp=UC_X86_REG_EBP, esp=UC_X86_REG_ESP,
                 eip=UC_X86_REG_EIP, eflags=UC_X86_REG_EFLAGS)
# Loops that wait for the mouse handler to change the button word without asking DOS anything.
WAITS = (0x17E81,)
MILLISECONDS_PER_LOOK = 5  # what one look at the clock or the keyboard costs


class Stop(Exception):
    pass


class Machine:
    def __init__(self, exe='CM2E16.EXE', game=ROOT / 'cm9798', writes=ROOT / 'work/oracle/disk',
                 start=(1998, 1, 1, 12, 0, 0), log=None, arguments=''):
        self.image = le.Image(Path(game) / exe, SLIDE)
        self.game, self.writes, self.log = Path(game), Path(writes), log
        self.writes.mkdir(parents=True, exist_ok=True)
        self.arguments = arguments.encode()     # the command line: `auto` plays by itself, `diag` writes cm2.out
        self.epoch = calendar.timegm(start + (0, 0, 0))
        self.milliseconds = 0
        self.files, self.next_handle = {}, 5
        self.heap, self.dos_memory = HEAP, DOS_MEMORY
        self.bank, self.video = 0, bytearray(0x80000)
        self.palette = bytearray(768)
        self.mode = 3
        self.mouse = [320, 240, 0]
        self.keys = []
        self.transfer = 0
        self.search = []
        self.unknown = {}
        self.idle = None               # called at every poll for input; it may press, or raise Stop
        self.failure = None
        self.limit = 20                # host seconds one run may take; a run stopped by it cannot be resumed
        self.uc = Uc(UC_ARCH_X86, UC_MODE_32)
        self._map()
        self.uc.hook_add(UC_HOOK_INTR, self._interrupt)
        self.uc.hook_add(UC_HOOK_MEM_INVALID, self._invalid)
        self.uc.hook_add(UC_HOOK_INSN, self._out, None, 1, 0, UC_X86_INS_OUT)
        self.uc.hook_add(UC_HOOK_INSN, self._in, None, 1, 0, UC_X86_INS_IN)
        for listing in WAITS:
            self.uc.hook_add(UC_HOOK_CODE, self._wait, None, listing + SLIDE, listing + SLIDE)
        self.dac = 0                   # next palette byte
        self.retrace = 0
        self.mouse_handler = None      # (address, event mask)
        self.pending = None            # a mouse event to deliver at the next poll
        self.interrupted = None

    # ---- memory -----------------------------------------------------------------------------------
    @staticmethod
    def at(listing):
        return listing + SLIDE

    def read(self, address, size):
        return bytes(self.uc.mem_read(address, size))

    def write(self, address, data):
        self.uc.mem_write(address, bytes(data))

    def u32(self, address):
        return struct.unpack('<I', self.read(address, 4))[0]

    def text(self, address, limit=400):
        return self.read(address, limit).split(b'\0', 1)[0]

    def get(self, name):
        return self.uc.reg_read(REGISTERS[name])

    def set(self, name, value):
        self.uc.reg_write(REGISTERS[name], value & 0xFFFFFFFF)

    def _map(self):
        uc, image = self.uc, self.image
        page = lambda n: (n + 0xFFF) & ~0xFFF
        uc.mem_map(0, LOW_SIZE)
        top = max(o['base'] + o['size'] for o in image.objects)
        uc.mem_map(image.base, page(top - image.base) + 0x1000)
        uc.mem_write(image.base, bytes(image.flat))
        uc.mem_map(HEAP, HEAP_SIZE)
        uc.mem_map(STACK, STACK_SIZE)

        def descriptor(base, limit, access):
            if limit > 0xFFFFF:
                limit, flags = limit >> 12, 0xC
            else:
                flags = 0x4
            return struct.pack('<HHBBBB', limit & 0xFFFF, base & 0xFFFF, base >> 16 & 0xFF, access,
                               flags << 4 | limit >> 16, base >> 24)
        table = (bytes(8) + descriptor(0, 0xFFFFFFFF, 0x9B) + descriptor(0, 0xFFFFFFFF, 0x93)
                 + descriptor(PSP, 0xFFFF, 0x93) + descriptor(ENVIRONMENT, 0xFFFF, 0x93))
        self.write(GDT, table)
        uc.reg_write(UC_X86_REG_GDTR, (0, GDT, len(table) - 1, 0))
        uc.reg_write(UC_X86_REG_CS, CODE_SELECTOR)
        for r in (UC_X86_REG_DS, UC_X86_REG_SS, UC_X86_REG_FS, UC_X86_REG_GS):
            uc.reg_write(r, DATA_SELECTOR)
        uc.reg_write(UC_X86_REG_ES, PSP_SELECTOR)
        self.write(PSP + 0x2C, struct.pack('<H', ENVIRONMENT_SELECTOR))
        self.write(PSP + 0x80, bytes([len(self.arguments) + 1]) + b' ' + self.arguments + b'\r')
        self.write(ENVIRONMENT, b'PATH=C:\\\0\0\1\0C:\\CM2.EXE\0')
        self.write(RETURN, b'\xcc')
        self.write(CALLBACK_RETURN, b'\xcd\xf0')
        self.set('esp', image.stack)
        self.set('eflags', 0x202)

    # ---- running ----------------------------------------------------------------------------------
    def boot(self):
        """Run from the program's entry until it exits or `idle` raises Stop."""
        self._go(self.image.entry)

    def resume(self):
        self._go(self.get('eip'))

    def _go(self, address):
        self.failure = None
        began = time.monotonic()
        try:
            self.uc.emu_start(address, RETURN, timeout=int(self.limit * 1e6))
        except UcError as error:
            self.failure = self.failure or Stop(f'{error} at {self.get("eip") - SLIDE:#x}')
        if not self.failure and self.get('eip') != RETURN and time.monotonic() - began >= self.limit:
            self.failure = Stop(f'still running after {self.limit} s at {self.get("eip") - SLIDE:#x}')
        if self.failure:
            raise self.failure

    def call(self, listing, eax=0, edx=0, ebx=0, ecx=0, *stack):
        """Call one original function (`listing` address, Watcom registers); its EAX as signed."""
        saved = self.get('esp')
        sp = STACK + STACK_SIZE - 0x1000
        self.write(sp - 4 * len(stack) - 4, struct.pack(f'<{len(stack) + 1}I', RETURN, *(x & 0xFFFFFFFF for x in stack)))
        self.set('esp', sp - 4 * len(stack) - 4)
        for name, value in dict(eax=eax, edx=edx, ebx=ebx, ecx=ecx).items():
            self.set(name, value)
        self._go(self.at(listing))
        self.set('esp', saved)
        value = self.get('eax')
        return value - (value >> 31 << 32)

    KEPT = ('milliseconds', 'next_handle', 'heap', 'dos_memory', 'bank', 'mode', 'transfer', 'dac',
            'mouse', 'mouse_handler', 'pending', 'interrupted', 'keys', 'video', 'palette')

    def snapshot(self):
        """The whole machine as plain data: `restore` it here or in another process, any number of times."""
        used = [(a, min(b + 1, self.heap) if a == HEAP else b + 1) for a, b, _ in self.uc.mem_regions()]
        return dict(registers={name: self.get(name) for name in REGISTERS},
                    segments=[self.uc.reg_read(r) for r in SEGMENTS],
                    control=self.uc.reg_read(UC_X86_REG_FPCW),
                    memory=[(a, self.read(a, b - a)) for a, b in used if b > a],
                    kept={k: copy.deepcopy(getattr(self, k)) for k in self.KEPT},
                    files={h: (f.name, f.mode, f.tell()) for h, f in self.files.items()},
                    disk={str(p.relative_to(self.writes)): p.read_bytes() for p in self.writes.rglob('*') if p.is_file()})

    def restore(self, state):
        for f in self.files.values():
            f.close()
        for path in self.writes.rglob('*'):
            if path.is_file() and str(path.relative_to(self.writes)) not in state['disk']:
                path.unlink()
        for name, data in state['disk'].items():
            (self.writes / name).parent.mkdir(parents=True, exist_ok=True)
            (self.writes / name).write_bytes(data)
        for address, data in state['memory']:
            self.write(address, data)
        self.uc.reg_write(UC_X86_REG_FPCW, state['control'])
        for register, value in zip(SEGMENTS, state['segments']):
            self.uc.reg_write(register, value)
        for name, value in state['registers'].items():
            self.set(name, value)
        for name, value in state['kept'].items():
            setattr(self, name, copy.deepcopy(value))
        self.files = {}
        for handle, (name, mode, offset) in state['files'].items():
            self.files[handle] = f = open(name, 'rb' if mode == 'rb' else 'r+b')
            f.seek(offset)

    def save_state(self, path):
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        Path(path).write_bytes(zlib.compress(pickle.dumps(self.snapshot()), 1))

    def load_state(self, path):
        self.restore(pickle.loads(zlib.decompress(Path(path).read_bytes())))

    # ---- picture ----------------------------------------------------------------------------------
    def _bank(self, bank):
        self.video[self.bank * 0x10000:(self.bank + 1) * 0x10000] = self.read(WINDOW, 0x10000)
        self.bank = bank & 7
        self.write(WINDOW, self.video[self.bank * 0x10000:(self.bank + 1) * 0x10000])

    def picture(self):
        """The screen: 640x480 palette indexes and the palette."""
        self._bank(self.bank)
        return bytes(self.video[:640 * 480]), bytes(self.palette)

    def save_picture(self, path):
        """The screen as a PNG."""
        self.picture()
        scale = bytes(min(255, v * 255 // 63) for v in range(64)) + bytes([255]) * 192
        palette = bytes(scale[v] for v in self.palette)
        rows = b''.join(b'\0' + bytes(self.video[y * 640:(y + 1) * 640]) for y in range(480))
        chunk = lambda kind, data: (struct.pack('>I', len(data)) + kind + data
                                    + struct.pack('>I', zlib.crc32(kind + data)))
        Path(path).write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>2I5B', 640, 480, 8, 3, 0, 0, 0))
                               + chunk(b'PLTE', palette) + chunk(b'IDAT', zlib.compress(rows)) + chunk(b'IEND', b''))

    # ---- ports and mouse ----------------------------------------------------------------------------
    def _out(self, uc, port, size, value, _):
        for k in range(size):
            byte = value >> 8 * k & 0xFF
            if port + k == 0x3C8:
                self.dac = byte * 3
            elif port + k == 0x3C9:
                self.palette[self.dac % 768] = byte & 63
                self.dac += 1

    def _in(self, uc, port, size, _):
        if port == 0x3DA:
            self.retrace ^= 9
            return self.retrace
        return 0

    def move_mouse(self, x, y, buttons=None):
        """Put the mouse at (x, y) with `buttons` down and tell the program's handler, as the driver does."""
        old = self.mouse[2]
        buttons = old if buttons is None else buttons
        self.mouse = [x, y, buttons]
        if not self.mouse_handler:
            return
        address, mask = self.mouse_handler
        event = 1 | (2 if buttons & ~old & 1 else 0) | (4 if old & ~buttons & 1 else 0) \
            | (8 if buttons & ~old & 2 else 0) | (16 if old & ~buttons & 2 else 0)
        if event & mask:
            self.pending = (address, event & mask, buttons, x, y)

    # ---- interrupts -------------------------------------------------------------------------------
    def _invalid(self, uc, access, address, size, value, _):
        self.failure = Stop(f'access to {address:#x} (size {size}) at {self.get("eip") - SLIDE:#x}')
        return False

    def _say(self, *words):
        if self.log:
            print(*words, file=self.log)

    def _interrupt(self, uc, number, _):
        try:
            handler = getattr(self, f'_int{number:02x}', None)
            if handler is None:
                raise Stop(f'interrupt {number:#x} at {self.get("eip") - SLIDE:#x}')
            handler()
        except Exception as error:      # Unicorn swallows a hook's exception: keep it and stop
            self.failure = error
            uc.emu_stop()

    def _flag(self, bit, on):
        flags = self.get('eflags')
        self.set('eflags', flags | bit if on else flags & ~bit)

    def _low(self, name, value):
        self.set(name, self.get(name) & 0xFFFF0000 | value & 0xFFFF)

    def _look(self):
        self.milliseconds += MILLISECONDS_PER_LOOK
        ticks = int((self.epoch % 86400 + self.milliseconds / 1000) * 18.2065)
        self.write(0x46C, struct.pack('<I', ticks))

    def _miss(self, what):
        if what not in self.unknown:
            self._say('unhandled', what, f'at {self.get("eip") - SLIDE:#x}')
        self.unknown[what] = self.unknown.get(what, 0) + 1

    def _int16(self):
        self._look()
        ah = self.get('eax') >> 8 & 0xFF
        if ah in (0x01, 0x11):
            self._ask()
            self._flag(ZERO, not self.keys)
            if self.keys:
                self._low('eax', self.keys[0])
        elif ah in (0x00, 0x10):
            if not self.keys:
                raise Stop(f'the program waits for a key at {self.get("eip") - SLIDE:#x}')
            self._low('eax', self.keys.pop(0))
        else:
            self._low('eax', 0)
        if ah in (0x01, 0x11) and self.pending:
            self._deliver()

    def _ask(self):
        """Let `idle` act on a poll. If it stops the run, the poll still completes, so a resume is clean."""
        if self.idle:
            try:
                self.idle(self)
            except Stop as stop:
                self.failure = stop
                self.uc.emu_stop()

    def _wait(self, uc, address, size, _):
        try:
            self._look()
            self._ask()
            if self.pending:
                self._deliver()
        except Exception as error:
            self.failure = error
            uc.emu_stop()

    def _deliver(self):
        """Far-call the program's mouse handler; int F0h at CALLBACK_RETURN resumes what it interrupted.

        The program sets the driver a horizontal range of 2560 and divides by four, hence x * 4."""
        address, event, buttons, x, y = self.pending
        self.pending = None
        self.interrupted = {name: self.get(name) for name in REGISTERS}
        sp = self.get('esp') - 8
        self.write(sp, struct.pack('<2I', CALLBACK_RETURN, CODE_SELECTOR))
        for name, value in dict(esp=sp, eax=event, ebx=buttons, ecx=x * 4, edx=y, esi=0, edi=0).items():
            self.set(name, value)
        self.set('eip', address)

    def _intf0(self):
        for name, value in self.interrupted.items():
            self.set(name, value)
        self.interrupted = None

    def _int33(self):
        function = self.get('eax') & 0xFFFF
        x, y, buttons = self.mouse
        if function == 0:
            self._low('eax', 0xFFFF); self._low('ebx', 2)
        elif function == 3:
            self._look()
            self._ask()
            x, y, buttons = self.mouse
            self._low('ebx', buttons); self._low('ecx', x); self._low('edx', y)
        elif function == 4:
            self.mouse[:2] = [self.get('ecx') & 0xFFFF, self.get('edx') & 0xFFFF]
        elif function == 0xC:
            self.mouse_handler = (self.get('edx'), self.get('ecx') & 0xFFFF)
            self._say('mouse handler', hex(self.get('edx') - SLIDE), hex(self.get('ecx') & 0xFFFF))
        elif function not in (7, 8, 0xF):
            self._miss(f'int33 {function:#x}')

    def _int10(self):
        ax = self.get('eax') & 0xFFFF
        if ax == 0x4F02:
            self.mode = self.get('ebx') & 0xFFFF
            self._low('eax', 0x4F)
        elif ax == 0x4F05:
            if not self.get('ebx') & 0x100:
                self._bank(self.get('edx') & 0xFFFF)
            self._low('eax', 0x4F)
        elif ax >> 8 == 0x0F:
            self._low('eax', 0x5003)
        elif ax >> 8 == 0:
            self.mode = ax & 0xFF
        else:
            self._miss(f'int10 {ax:#x}')

    def _int31(self):
        ax = self.get('eax') & 0xFFFF
        self._flag(CARRY, False)
        if ax == 0x0006:
            base = {PSP_SELECTOR: PSP, ENVIRONMENT_SELECTOR: ENVIRONMENT}.get(self.get('ebx') & 0xFFFF, 0)
            self._low('ecx', base >> 16); self._low('edx', base)
        elif ax == 0x0100:
            size = (self.get('ebx') & 0xFFFF) * 16
            self._low('eax', self.dos_memory >> 4); self._low('edx', DATA_SELECTOR)
            self.dos_memory += size
        elif ax == 0x0300:
            self._real_mode(self.get('ebx') & 0xFF, self.get('edi'))
        elif ax == 0x0400:
            self._low('eax', 0x5A); self._low('ebx', 1); self.set('ecx', 4)
        elif ax == 0x0500:
            self.write(self.get('edi'), struct.pack('<12I', *[HEAP + HEAP_SIZE - self.heap] * 1, *[(HEAP + HEAP_SIZE - self.heap) >> 12] * 6,
                                                    *[0xFFFFFFFF] * 5))
        elif ax == 0x0501:
            size = (self.get('ebx') & 0xFFFF) << 16 | self.get('ecx') & 0xFFFF
            address = self._allocate(size)
            self._flag(CARRY, address is None)
            if address is not None:
                self._low('ebx', address >> 16); self._low('ecx', address)
                self._low('esi', address >> 16); self._low('edi', address)
        elif ax in (0x0101, 0x0502, 0x0600, 0x0601):
            pass
        else:
            self._miss(f'int31 {ax:#x}')
            self._flag(CARRY, True)

    def _allocate(self, size):
        address = self.heap
        if address + size > HEAP + HEAP_SIZE:
            return None
        self.heap = (address + size + 0xFFF) & ~0xFFF
        return address

    def _real_mode(self, number, registers):
        ax = struct.unpack('<H', self.read(registers + 0x1C, 2))[0]
        edi, es = self.u32(registers), struct.unpack('<H', self.read(registers + 0x22, 2))[0]
        address = es * 16 + (edi & 0xFFFF)
        if number == 0x10 and ax == 0x4F00:
            self.write(address, b'VESA' + struct.pack('<H', 0x102))
        elif number == 0x10 and ax == 0x4F01:
            self.write(address, struct.pack('<HBBHHHHIH', 0x1B, 7, 0, 64, 64, WINDOW >> 4, 0, 0, 640)
                       + struct.pack('<HHBBBBB', 640, 480, 8, 16, 1, 8, 1))
        else:
            return self._miss(f'real mode int{number:02x} {ax:#x}')
        self.write(registers + 0x1C, struct.pack('<H', 0x4F))

    # ---- DOS --------------------------------------------------------------------------------------
    def _path(self, address, creating=False):
        name = self.text(address).decode('latin1').replace('\\', '/').split(':')[-1].lstrip('/')
        parts = [p for p in name.split('/') if p not in ('', '.')]
        name = '/'.join(parts).lower()
        written = self.writes / name
        if creating or written.exists():
            return written
        if not hasattr(self, '_names'):
            self._names = {str(p.relative_to(self.game)).lower(): p for p in self.game.rglob('*') if p.is_file()}
        return self._names.get(name, self.game / name)

    def _fail(self, code):
        self._flag(CARRY, True)
        self._low('eax', code)

    def _int21(self):
        ax = self.get('eax') & 0xFFFF
        ah, al = ax >> 8, ax & 0xFF
        ebx, ecx, edx = self.get('ebx'), self.get('ecx'), self.get('edx')
        self._flag(CARRY, False)
        now = lambda: time.gmtime(self.epoch + self.milliseconds // 1000)
        if ah == 0x30:
            self.set('eax', 7)
        elif ax == 0xFF00:
            self.set('eax', 0x4734FFFF)     # 'G4': DOS/4GW
        elif ah == 0x4A or ah == 0x48:
            if ah == 0x48:
                address = self._allocate((ebx & 0xFFFFFFFF) * 16)
                self._fail(8) if address is None else self.set('eax', address)
        elif ah == 0x3D or ah == 0x3C:
            path = self._path(edx, creating=ah == 0x3C or al & 3)
            if ah == 0x3D and al & 3 and not path.exists():
                source = self._path_of_original(edx)
                if source:
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(source.read_bytes())
            self._say('create' if ah == 0x3C else 'open', path.name, '' if path.exists() or ah == 0x3C else 'MISSING')
            try:
                path.parent.mkdir(parents=True, exist_ok=True) if ah == 0x3C else None
                f = open(path, 'w+b' if ah == 0x3C else 'r+b' if al & 3 else 'rb')
            except OSError:
                return self._fail(2)
            self.files[self.next_handle] = f
            self.set('eax', self.next_handle)
            self.next_handle += 1
        elif ah == 0x3E:
            f = self.files.pop(ebx & 0xFFFF, None)
            if f: f.close()
        elif ah == 0x3F:
            f = self.files.get(ebx & 0xFFFF)
            data = f.read(ecx) if f else b''
            self.write(edx, data)
            self.set('eax', len(data))
        elif ah == 0x40:
            f = self.files.get(ebx & 0xFFFF)
            data = self.read(edx, ecx)
            if f: f.write(data)
            else: self._say('console', data)
            self.set('eax', ecx)
        elif ah == 0x42:
            f = self.files.get(ebx & 0xFFFF)
            if not f: return self._fail(6)
            offset = (ecx & 0xFFFF) << 16 | edx & 0xFFFF
            position = f.seek(offset - (offset >> 31 << 32) if al else offset, al)
            self._low('eax', position); self._low('edx', position >> 16)
        elif ah == 0x44:
            self._low('edx', 0 if (ebx & 0xFFFF) in self.files else 0x80D3)
        elif ah == 0x2A:
            t = now()
            self._low('ecx', t.tm_year); self._low('edx', t.tm_mon << 8 | t.tm_mday); self._low('eax', (t.tm_wday + 1) % 7)
        elif ah == 0x2C:
            self._look()
            t = now()
            self._low('ecx', t.tm_hour << 8 | t.tm_min)
            self._low('edx', t.tm_sec << 8 | self.milliseconds % 1000 // 10)
        elif ah == 0x36:
            self._low('eax', 64); self._low('ebx', 0x7FFF); self._low('ecx', 512); self._low('edx', 0xFFFF)
        elif ah == 0x19:
            self._low('eax', 2)
        elif ah == 0x47:
            self.write(self.get('esi'), b'\0')
        elif ah == 0x43:
            if not self._path(edx).exists(): return self._fail(2)
            self._low('ecx', 0x20)
        elif ah == 0x41:
            path = self.writes / self._path(edx).name.lower()
            path.unlink() if path.exists() else self._fail(2)
        elif ah == 0x0B:                # kbhit
            self._look()
            self._ask()
            self._low('eax', ax & 0xFF00 | (0xFF if self.keys else 0))
            if self.pending:
                self._deliver()
        elif ah in (0x07, 0x08):        # getch
            if not self.keys:
                raise Stop(f'the program waits for a key at {self.get("eip") - SLIDE:#x}')
            self._low('eax', ax & 0xFF00 | self.keys.pop(0) & 0xFF)
        elif ah in (0x25, 0x0E, 0x3B, 0x49, 0x1A, 0x57, 0x58):
            if ah == 0x1A: self.transfer = edx
        elif ah == 0x35:
            self.set('ebx', 0)
        elif ah in (0x4E, 0x4F):
            path = self._path(edx) if ah == 0x4E else None
            if not (path and path.exists()): return self._fail(18)
            self.write(self.transfer + 0x15, struct.pack('<BHHI', 0x20, 0, 0x2A21, path.stat().st_size)
                       + path.name.upper().encode()[:12] + b'\0')
        elif ah == 0x4C:
            raise Stop(f'the program exits with {al}')
        else:
            self._miss(f'int21 {ax:#x}')

    def _path_of_original(self, address):
        name = self.text(address).decode('latin1').replace('\\', '/').split(':')[-1].lstrip('/').lower()
        self._path(address)
        return self._names.get(name) if hasattr(self, '_names') else None

    def _int2f(self):
        self._miss(f'int2f {self.get("eax") & 0xFFFF:#x}')
