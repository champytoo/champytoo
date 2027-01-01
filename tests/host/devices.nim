## What is connected to the PC: the clock, the disk, the graphics card, the keyboard and the mouse.

import std/[algorithm, deques, locks, options, os, sequtils, strutils, tables, times]
import addresses, processor
import app/player_input
import io/game_files
import original_saves/original_memory
import ui/[controls, pictures]
import ui/page except Picture

export controls, pictures

# --- Clock ---
# The program's time: a clock that only moves when looked at, so that a run can be repeated.

type Clock* = object
  start: Time ## when the program started
  passed: Duration ## since then, at the last look
  timePerLook: Duration

const
  usualStep = initDuration(milliseconds = 5)
  ticksPerSecond = 18.2065
  secondsPerDay = 24 * 60 * 60

func newRepeatableClock*(start: Time): Clock =
  ## A clock that starts at `start` and moves by the same step at every look.
  Clock(start: start, timePerLook: usualStep)

func setStep*(clock: var Clock; timePerLook: Duration) =
  ## Let the clock run faster or slower.
  clock.timePerLook = timePerLook

func `$`*(clock: Clock): string =
  ## When the program started and how long ago that is, for `continueFrom`.
  $clock.start.toUnix & " " & $clock.passed.inNanoseconds

proc continueFrom*(clock: var Clock; description: string) =
  ## Go on from the time of another clock.
  let numbers = description.split
  clock.start = fromUnix(numbers[0].parseBiggestInt)
  clock.passed = initDuration(nanoseconds = numbers[1].parseBiggestInt)

func look*(clock: var Clock) = clock.passed += clock.timePerLook
  ## Move the clock on.

proc date*(clock: Clock): DateTime =
  ## The date and time at the last look.
  (clock.start + clock.passed).utc

proc ticks*(clock: Clock): uint32 =
  ## The time of day at the last look, in the ticks that the BIOS counts.
  let midnight = initDuration(days = clock.start.toUnix div secondsPerDay)
  let sinceMidnight = clock.start - fromUnix(0) - midnight + clock.passed
  uint32(float(sinceMidnight.inMilliseconds) / 1000 * ticksPerSecond)

# --- Disk ---
# The program's folder: the game's own files, under a second folder for what it writes.
#
# The game's folder is only ever read. A file opened for writing is copied to the other folder
# first, and from then on that copy is the file.
#
# The files of a snapshot are large, and few of them are ever opened. So they stay in the snapshot
# until somebody wants them.

type
  Stretch* = object
    ## A part of a file.
    path*: string
    start*: int64
    size*: int
  Disk* = object
    writtenFolder*: string
    waiting: TableRef[string, Stretch] ## written files that are not in that folder yet, by name
    game*: GameFiles ## the game's own files
  OpenMode* = enum
    reading, changing, creating
  FileOrigin* = enum
    fromStart, fromHere, fromEnd
  DiskFile* = ref object
    ## An open file, or the console, whose `file` is nil.
    name*, path: string
    mode*: OpenMode
    file: File
    lastAction: LastAction
  LastAction = enum
    neither, read, written

const devices = ["nul", "con"] ## DOS keeps these names for its null device and the console

func nameOf(dosPath: string): string =
  ## The file's name in lower case, without the drive and the folders: the program only has one.
  dosPath[dosPath.rfind({'\\', '/', ':'}) + 1 .. ^1].toLowerAscii

proc newDisk*(gameFolder, writtenFolder: string): Disk =
  ## The program's folder. Both folders must exist.
  Disk(writtenFolder: writtenFolder, waiting: newTable[string, Stretch](),
       game: openGameFiles(gameFolder))

proc read*(stretch: Stretch): string =
  let file = open(stretch.path)
  defer: file.close
  file.setFilePos(stretch.start)
  result = newString(stretch.size)
  if stretch.size > 0 and file.readBuffer(addr result[0], stretch.size) != stretch.size:
    raise newException(IOError, stretch.path & " is not whole")

func writtenPath(disk: Disk; dosPath: string): string =
  ## Where the program's own version of a file is, or would be.
  disk.writtenFolder / nameOf(dosPath)

proc bring(disk: Disk; name: string) =
  ## Let a written file be in the folder, if there is one with this name.
  var stretch: Stretch
  if disk.waiting.pop(name, stretch): writeFile(disk.writtenFolder / name, stretch.read)

proc findPath*(disk: Disk; dosPath: string): Option[string] =
  ## The file the program gets when it reads `dosPath`.
  disk.bring(nameOf(dosPath))
  let written = disk.writtenPath(dosPath)
  if fileExists(written): some(written) else: disk.game.findPath(nameOf(dosPath))

func isDevice(name: string): bool = nameOf(name) in devices

func isConsole*(file: DiskFile): bool =
  ## Is it the console, and not a file?
  nameOf(file.name) == "con"

proc open*(disk: Disk; dosPath: string; mode: OpenMode): Option[DiskFile] =
  ## Open a file or a device. Without a mode of `creating`, it has to be there.
  if dosPath.isDevice: return some(DiskFile(name: dosPath))
  let written = disk.writtenPath(dosPath)
  let existing = disk.findPath(dosPath)
  if mode != creating and existing.isNone: return none(DiskFile)
  if mode == changing and existing.get != written: copyFile(existing.get, written)
  let path = if mode == reading: existing.get else: written
  let fileMode = case mode
    of reading: fmRead
    of changing: fmReadWriteExisting
    of creating: fmReadWrite
  some DiskFile(name: dosPath, path: path, mode: mode,
                file: open(path, fileMode, bufSize = 0))

proc prepare(file: DiskFile; action: LastAction) =
  ## C files need a seek between reading and writing.
  if file.lastAction != action: file.file.setFilePos(0, fspCur)
  file.lastAction = action

proc read*(file: DiskFile; size: Natural): string =
  ## The next `size` bytes, or as many as there are.
  if file.file == nil or size == 0: return ""
  file.prepare(LastAction.read)
  result = newString(size)
  result.setLen file.file.readBuffer(addr result[0], size)

proc write*(file: DiskFile; data: string) =
  ## Write `data` at the place the file is at.
  if file.file == nil: return
  file.prepare(written)
  file.file.write(data)

proc seek*(file: DiskFile; distance: int; origin: FileOrigin): int64 =
  ## Move to another place, and return it.
  if file.file == nil: return 0
  file.file.setFilePos(distance, case origin
    of fromStart: fspSet
    of fromHere: fspCur
    of fromEnd: fspEnd)
  file.file.getFilePos

proc position*(file: DiskFile): int64 =
  ## The place the file is at.
  if file.file == nil: 0 else: file.file.getFilePos

proc cut*(file: DiskFile) =
  ## End the file at the place it is at.
  if file.file == nil: return
  let size = file.file.getFilePos
  file.file.close
  writeFile(file.path, readFile(file.path)[0 ..< size])
  file.file = open(file.path, fmReadWriteExisting, bufSize = 0)
  file.file.setFilePos(0, fspEnd)

proc close*(file: DiskFile) =
  if file.file != nil: file.file.close
  file.file = nil

proc delete*(disk: Disk; dosPath: string): bool =
  ## Delete the program's own version of a file; true if there was one.
  disk.bring(nameOf(dosPath))
  result = fileExists(disk.writtenPath(dosPath))
  if result: removeFile(disk.writtenPath(dosPath))

proc writtenFiles*(disk: Disk): seq[string] =
  ## The names of all files that the program has written.
  result = toSeq(disk.waiting.keys)
  for kind, path in walkDir(disk.writtenFolder, relative = true):
    if kind == pcFile: result.add path
  result.sort

proc readWritten*(disk: Disk; name: string): string =
  ## The contents of a file that the program has written.
  if name in disk.waiting: disk.waiting[name].read else: readFile(disk.writtenFolder / name)

proc replaceWritten*(disk: Disk; name, contents: string) =
  ## Give the program a file that it has written before.
  disk.waiting.del(name)
  writeFile(disk.writtenFolder / name, contents)

proc replaceWritten*(disk: Disk; name: string; contents: Stretch) =
  ## The same with what is in another file, which has to stay as it is.
  discard disk.delete(name)
  disk.waiting[name] = contents

# --- Graphics card ---
# The graphics card: a picture of 640x480 in 256 colors, which the program sees through a window
# of 64 KB, one bank at a time.

const
  bankSize = 0x10000
  bankCount = 8
  levelCount = 64 ## of each part of a color

type
  PaletteLevels* = array[256 * 3, uint8] ## of red, green and blue, as the card knows them
  CardContents* = object
    ## All that the card remembers.
    banks: array[bankCount * bankSize, uint8] ## the shown bank is older here than in the window
    palette: PaletteLevels
    shownBank, paletteAt, status: int32
  GraphicsCard* = object
    contents*: CardContents
    turn: Lock ## held while a picture is copied, or a bank is changed

proc init*(card: var GraphicsCard) =
  ## Prepare the card to be used by more than one thread.
  initLock(card.turn)

proc showBank*(card: var GraphicsCard; memory: OriginalMemory; bank: int) =
  ## Show another part of the picture in the window.
  let window = memory.place(videoWindow, bankSize)
  template bankAt(number: int32): untyped = card.contents.banks[number.int * bankSize]
  withLock card.turn:
    copyMem(addr bankAt(card.contents.shownBank), window, bankSize)
    card.contents.shownBank = int32(bank and (bankCount - 1))
    copyMem(window, addr bankAt(card.contents.shownBank), bankSize)

proc copyPicture*(card: var GraphicsCard; memory: OriginalMemory; picture: var Picture) =
  ## Copy what is on the screen now, without disturbing the program.
  withLock card.turn:
    copyMem(addr picture, addr card.contents.banks, sizeof(picture))
    let start = card.contents.shownBank.int * bankSize
    if start < sizeof(picture):
      let size = min(bankSize, sizeof(picture) - start)
      copyMem(addr picture[start], memory.place(videoWindow, size), size)

func toPalette*(levels: PaletteLevels): Palette =
  ## The colors, with 256 levels for the card's 64.
  func scale(level: uint8): uint8 = uint8(level.int * 255 div (levelCount - 1))
  result = default(Palette)
  for i, color in result.mpairs:
    color = Color(red: scale(levels[3 * i]), green: scale(levels[3 * i + 1]),
                  blue: scale(levels[3 * i + 2]))

func choosePaletteEntry*(card: var GraphicsCard; index: uint8) =
  ## The next levels are for this color and those after it.
  card.contents.paletteAt = 3 * index.int32

func addPaletteLevel*(card: var GraphicsCard; level: uint8) =
  ## The next level of red, green or blue.
  let at = card.contents.paletteAt mod card.contents.palette.len
  card.contents.palette[at] = level and (levelCount - 1)
  inc card.contents.paletteAt

func readStatus*(card: var GraphicsCard): uint32 =
  ## The program waits for the screen's retrace, so its bits have to come and go.
  const retraceBits = 9
  card.contents.status = retraceBits - card.contents.status
  uint32(card.contents.status)

# --- Input ---
# The keyboard and the mouse as the program sees them, which is only when it asks for them.

type
  MouseChange* = enum
    ## What the driver of the mouse can report, in the order of its bits.
    moved, leftDown, leftUp, rightDown, rightUp
  MouseHandler* = object
    ## The program's own routine for the mouse, and what it wants to hear of.
    address*: Address
    wanted*: set[MouseChange]
  Input* = object
    keys: Deque[uint16] ## BIOS codes: scan code above, character below
    mouse*: MouseState ## as the program knows it
    mouseEvents: Deque[MouseState]
    lookouts: int ## requests for input since a button last changed
    handler*: Option[MouseHandler]
    interrupted*: Option[Registers] ## where the program was when its mouse handler was called

const lookoutsBetweenButtons = 3 ## the program must see a press before its release

const biosCodes: array[SpecialKey, uint16] = [
  0x001B, # which no real key has: the original takes it for Escape
  0x011B, 0x0E08, 0x1C0D,
  0x0001, 0x0002] # which nobody can press in the original

func toBios*(key: SpecialKey): uint16 = biosCodes[key]

func toKeyCode*(bios: uint16): KeyCode =
  ## The key that has this code.
  for key, code in biosCodes:
    if code == bios: return key.code
  char(bios).code

func newInput*(): Input =
  ## No keys waiting, the mouse in the middle.
  Input(mouse: restingMouse(), lookouts: lookoutsBetweenButtons)

func pressKey*(input: var Input; code: uint16) =
  ## Add a key.
  input.keys.addLast code

func nextKey*(input: Input): Option[uint16] =
  ## The key that the program gets next, if one was pressed.
  if input.keys.len > 0: some(input.keys.peekFirst) else: none(uint16)

func takeKey*(input: var Input): Option[uint16] =
  ## The next key, which the program has then taken.
  result = input.nextKey
  if result.isSome: input.keys.popFirst

func takeCharacter*(input: var Input): Option[uint8] =
  ## The next key's character. A key without one gives 0 and then its scan code.
  let key = input.takeKey
  if key.isNone: return none(uint8)
  result = some(uint8(key.get and 0xFF))
  if result.get == 0: input.keys.addFirst key.get shr 8

func moveMouse*(input: var Input; state: MouseState) =
  ## The mouse is somewhere else now, or its buttons are. The program only gets the last of several
  ## moves.
  if input.mouseEvents.len > 0 and input.mouseEvents.peekLast.buttons == state.buttons:
    input.mouseEvents.popLast
  input.mouseEvents.addLast state

func mouseWaiting*(input: Input): bool =
  ## Is there a move or a button that the program has not heard of?
  input.mouseEvents.len > 0

func noteRequest*(input: var Input) =
  ## The program asks for input.
  inc input.lookouts

func describeChange(before, after: MouseState): set[MouseChange] =
  result = {moved}
  if leftButton in after.buttons - before.buttons: result.incl leftDown
  if leftButton in before.buttons - after.buttons: result.incl leftUp
  if rightButton in after.buttons - before.buttons: result.incl rightDown
  if rightButton in before.buttons - after.buttons: result.incl rightUp

func takeMouse*(input: var Input): set[MouseChange] =
  ## Let the program know of the next move or button, and return what changed: nothing if there is
  ## none, or if it is still busy with the last.
  if not input.mouseWaiting or input.interrupted.isSome: return {}
  let next = input.mouseEvents.peekFirst
  if next.buttons != input.mouse.buttons:
    if input.lookouts < lookoutsBetweenButtons: return {}
    input.lookouts = 0
  result = describeChange(input.mouse, next)
  input.mouse = next
  input.mouseEvents.popFirst

# --- Controls ---
# What can be clicked on the original's current screen.
#
# Every screen fills in one table of areas, and one routine compares the mouse with it.

const
  controlSize* = 22
  controlCount* = 150
  activeAt = 10'u32
  draggableAt = 18'u32
  opensPlayers* = 0xA3AF82'u32.listed ## whether this page has controls that open a player's page
  opensManagers = 0xA3AF84'u32.listed
  opensClubs* = 0xA3AF86'u32.listed
  pageCountsAt = [0xA4495E'u32, 0xA44962, 0xA44963, 0xA44964] ## competition, manager, player, club
  none = -1
  glassColor = -2

func readField(memory: OriginalMemory; number: int; offset: uint32): int =
  int(memory.read(controlsAt + uint32(number * controlSize) + offset, int16))

func readControl*(memory: OriginalMemory; number: int): Control =
  ## A control, whether it is in force or not.
  template read(offset: uint32): int = memory.readField(number, offset)
  Control(number: number, area: area(read(0), read(2), read(4), read(6)))

func isActive(memory: OriginalMemory; number: int): bool =
  memory.readField(number, activeAt) != 0

func readControls*(memory: OriginalMemory): seq[Control] =
  ## The areas in force.
  result = @[]
  for number in 0 ..< controlCount:
    if memory.isActive(number): result.add memory.readControl(number)

func isDraggable*(memory: OriginalMemory; number: int): bool =
  ## Is it a control that is dragged rather than clicked?
  memory.readField(number, draggableAt) != 0

func indexOf[Id](id: Option[Id]): int = (if id.isSome: int(id.get) else: none)

proc addControl*(memory: OriginalMemory; target: Target) =
  ## Let an area of a page of ChampyToo be clicked.
  let color = if target.box.isNone: none
              elif target.box.get.isGlass: glassColor
              else: target.box.get.color
  let start = controlsAt + uint32(target.number * controlSize)
  for i, value in [target.area.x, target.area.y, target.area.width, target.area.height, color,
                   ord(not target.isResting), indexOf(target.club), indexOf(target.player),
                   indexOf(target.manager),
                   ord(target.isDraggable), ord(target.isHint)]:
    memory.write(start + uint32(2 * i), int16(value))
  if target.player.isSome: memory.write(opensPlayers, 1'i16)
  if target.manager.isSome: memory.write(opensManagers, 1'i16)
  if target.club.isSome: memory.write(opensClubs, 1'i16)

func readPageCounts*(memory: OriginalMemory): PageCounts =
  ## How many pages of each kind are open. The original limits that.
  result = default(PageCounts)
  for i, count in result.mpairs: count = memory.read(pageCountsAt[i].listed, uint8)

proc writePageCounts*(memory: OriginalMemory; counts: PageCounts) =
  for i, count in counts: memory.write(pageCountsAt[i].listed, count)
