#!/usr/bin/env python3
"""Load a DOS/4GW LE executable: objects, relocations, and the flat image the game runs from.

    python3 tools/le.py cm9798-official/CM2E16.EXE            # header, objects, relocation counts
    python3 tools/le.py cm9798-official/CM2E16.EXE --out work/og   # work/og.bin (flat, from 0x10000) and work/og.relocs

The flat image is linked at the addresses the header asks for (code 0x10000, data 0xE0000), so a
listing address, a Ghidra address and an emulator address are all the same number.
"""
import argparse
import struct
from pathlib import Path


class Image:
    def __init__(self, path, slide=0):
        """`slide` moves the whole image up, as DOS/4GW does: listing address + slide = run address."""
        data = self.data = Path(path).read_bytes()
        self.stub, self.header = self._find_header(data)
        h = self.header
        u32 = lambda off: struct.unpack_from('<I', data, h + off)[0]
        self.pages, self.entry_object, self.eip = u32(0x14), u32(0x18), u32(0x1C)
        self.stack_object, self.esp = u32(0x20), u32(0x24)
        self.page_size, self.last_page = u32(0x28), u32(0x2C)
        table, count = u32(0x40), u32(0x44)
        self.objects = []
        for i in range(count):
            size, base, flags, page, n, _ = struct.unpack_from('<6I', data, h + table + 24 * i)
            self.objects.append(dict(size=size, base=base + slide, flags=flags, page=page, pages=n))
        self.page_table = h + u32(0x68)
        self.record_table = h + u32(0x6C)
        self.data_pages = self.stub + u32(0x80)
        self.base = self.objects[0]['base']
        self.entry = self.objects[self.entry_object - 1]['base'] + self.eip
        self.stack = self.objects[self.stack_object - 1]['base'] + self.esp
        self.relocs = []      # (site, target, source type)
        self.bad = []         # (site, object number, target) records that name no object
        self.flat = self._link()

    @staticmethod
    def _find_header(data):
        at = -1
        while (at := data.find(b'MZ', at + 1)) >= 0:
            if at + 0x40 > len(data):
                break
            new = at + struct.unpack_from('<I', data, at + 0x3C)[0]
            if data[new:new + 4] == b'LE\0\0':
                return at, new
        raise ValueError('no LE header bound to an MZ stub')

    def _link(self):
        top = max(o['base'] + o['pages'] * self.page_size for o in self.objects)
        flat = bytearray(top - self.base)
        for o in self.objects:
            for k in range(o['pages']):
                page = o['page'] - 1 + k
                size = self.last_page if page == self.pages - 1 else self.page_size
                src = self.data_pages + page * self.page_size
                dst = o['base'] - self.base + k * self.page_size
                flat[dst:dst + size] = self.data[src:src + size]
        for o in self.objects:
            for k in range(o['pages']):
                self._relocate(flat, o['page'] - 1 + k, o['base'] + k * self.page_size)
        return flat

    def _relocate(self, flat, page, address):
        d = self.data
        at, end = struct.unpack_from('<2I', d, self.page_table + 4 * page)
        at, end = at + self.record_table, end + self.record_table
        while at < end:
            source, flags = d[at], d[at + 1]
            at += 2
            if source & 0x20:
                raise ValueError('source lists are not handled')
            offset = struct.unpack_from('<h', d, at)[0]
            at += 2
            if flags & 3:
                raise ValueError(f'reference type {flags & 3} is not internal')
            if flags & 0x40:
                number = struct.unpack_from('<H', d, at)[0]; at += 2
            else:
                number = d[at]; at += 1
            kind = source & 0xF
            target = 0
            if kind != 2:                      # a selector fixup has no offset
                if flags & 0x10:
                    target = struct.unpack_from('<I', d, at)[0]; at += 4
                else:
                    target = struct.unpack_from('<H', d, at)[0]; at += 2
            site = address + offset
            if number > len(self.objects):     # a record that was patched out names no object
                self.bad.append((site, number, target))
                continue
            value = self.objects[number - 1]['base'] + target
            i = site - self.base
            if kind == 7:                      # 32-bit offset
                self._put(flat, i, value)
            elif kind == 8:                    # 32-bit self-relative
                self._put(flat, i, (value - site - 4) & 0xFFFFFFFF)
            self.relocs.append((site, value, kind))

    @staticmethod
    def _put(flat, i, value):
        for k, b in enumerate(struct.pack('<I', value)):   # a record may straddle two pages
            if 0 <= i + k < len(flat):
                flat[i + k] = b


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('exe')
    p.add_argument('--out', help='prefix for the .bin and .relocs files')
    a = p.parse_args()
    im = Image(a.exe)
    print(f'entry {im.entry:#x}  stack {im.stack:#x}')
    for i, o in enumerate(im.objects, 1):
        print(f"object {i}: base {o['base']:#x} size {o['size']:#x} file {o['pages'] * im.page_size:#x} flags {o['flags']:#x}")
    kinds, areas = {}, {}
    code_end = im.objects[0]['base'] + im.objects[0]['size']
    for site, target, kind in im.relocs:
        kinds[kind] = kinds.get(kind, 0) + 1
        key = ('code' if site < code_end else 'data') + '->' + ('code' if target < code_end else 'data')
        areas[key] = areas.get(key, 0) + 1
    print('relocations', len(im.relocs), 'by type', kinds, areas)
    for site, number, target in im.bad:
        print(f'record at {site:#x} names object {number}, target {target:#x}: left unrelocated')
    if a.out:
        Path(a.out).parent.mkdir(parents=True, exist_ok=True)
        Path(a.out + '.bin').write_bytes(im.flat)
        rows = sorted(set(im.relocs))
        Path(a.out + '.relocs').write_text(''.join(f'{s:x} {t:x} {k}\n' for s, t, k in rows))


if __name__ == '__main__':
    main()
