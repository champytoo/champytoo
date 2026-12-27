## The original's saved games, and its own way to load and create them.

import std/options
import ../mode/game_shelf
import ../sim/games
import ../ui/page
import ../io/texts
import computer, guest_memory, layout, live_game, processor

type
  OriginalShelf = ref object of GameShelf
    computer: Computer
  Loading = object
    ## A routine that loads something, and what it is given.
    routine: Address
    takesSlot: bool
    mode: Option[int]

const
  folderAt = 0x8BC578'u32.listed
  mostFolderLetters = 0x4F
  slotNamesAt = 0x8BC770'u32.listed
  slotNameSize = 0x50
  slotAt = 0xA44977'u32.listed
  noSlot = 99'u8
  priceLevelAt = 0x8BC5C8'u32.listed ## what money is worth now, which changes each season
  titleColorsAt = [0xA3AF98'u32.listed, 0xA3AF96'u32.listed]
  settingUpAt = 0xA44965'u32.listed
  gameStartedAt = 0xA44960'u32.listed ## the main loop looks at these two
  dayDoneAt = 0xA4495C'u32.listed
  isNewAt = 0xA4496A'u32.listed ## some competitions are drawn otherwise in the first season
  stepCountAt = 0xA06EE8'u32.listed ## for showing how far loading is
  stepsDoneAt = 0xA06D50'u32.listed
  stepsForNew = 0x7B'i32
  stepsForSaved = 0xA'i32
  today = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  lastSaved = [0xA44974'u32.listed, 0xA44968'u32.listed, 0xA44967'u32.listed]

  readFolderName = 0xBF577'u32
  readTables = 0x36190'u32
  readBestManagers = 0x365C4'u32
  readSlotNames = 0x36704'u32
  writeSlotNames = 0x367A0'u32
  isSlotUsed = 0x3C8FC'u32
  deleteSlot = 0x3C95C'u32

func loads(routine: Address; takesSlot = false; mode = none(int)): Loading =
  Loading(routine: routine, takesSlot: takesSlot, mode: mode)

const
  (fresh, again, stored) = (some(1), some(2), some(0))
  creation: array[LoadingStep, seq[Loading]] = [
    @[loads(0x37238, mode = fresh)], @[loads(0x38294, mode = fresh), loads(0x37238, mode = again)],
    @[loads(0x39B80, mode = fresh)], @[loads(0x3B0E4, mode = fresh)], @[loads(0x3BC1C)],
    @[loads(0x3BD60, takesSlot = true)], @[loads(0x3BEEC, takesSlot = true)],
    @[loads(0x3C078, takesSlot = true), loads(0x3C10C, takesSlot = true)],
    @[loads(0x3C770, takesSlot = true)], @[loads(0x3C9AC)], @[loads(0x46014)]]
  restoration = [
    loads(0x36804, takesSlot = true), loads(0x36A20, takesSlot = true),
    loads(0x36DF8, takesSlot = true), loads(0x36F90, takesSlot = true),
    loads(0x370F8, takesSlot = true),
    loads(0x37238, takesSlot = true, mode = stored),
    loads(0x38294, takesSlot = true, mode = stored),
    loads(0x39B80, takesSlot = true, mode = stored),
    loads(0x3B0E4, takesSlot = true, mode = stored), loads(0x3C9AC)]

proc newShelf*(computer: Computer): GameShelf = OriginalShelf(computer: computer)

method beginStart(shelf: OriginalShelf) =
  let memory = shelf.computer.memory
  for i, color in [titleColors.text, titleColors.background]:
    memory.write(titleColorsAt[i], uint16(color))
  memory.write(settingUpAt, 1'u8)

method readShared(shelf: OriginalShelf) =
  let computer = shelf.computer
  computer.call(readFolderName, {eax: int(folderAt), edx: mostFolderLetters + 1})
  for routine in [readTables, readBestManagers, readSlotNames]: computer.call(routine, noRegisters)

method endStart(shelf: OriginalShelf) =
  let memory = shelf.computer.memory
  for i, place in lastSaved: memory.write(place, memory.read(today[i], uint8))
  memory.write(gameStartedAt, 1'u8)
  memory.write(dayDoneAt, 0'u8)
  memory.write(settingUpAt, 0'u8)

method readFolder(shelf: OriginalShelf): string = shelf.computer.memory.readText(folderAt).decode

method changeFolder(shelf: OriginalShelf; folder: string) =
  let bytes = folder.encode
  shelf.computer.memory.writeBytes(folderAt, bytes[0 ..< min(bytes.len, mostFolderLetters)] & "\0")

func nameAt(slot: SlotNumber): Address = slotNamesAt + Address((slot - 1) * slotNameSize)

method readSlots(shelf: OriginalShelf): Slots =
  for number, slot in result.mpairs:
    slot.name = shelf.computer.memory.readText(nameAt(number)).decode
    slot.isUsed = (shelf.computer.call(isSlotUsed, {eax: int(number)}) and 0xFF) != 0

method choose(shelf: OriginalShelf; slot: Option[SlotNumber]) =
  shelf.computer.memory.write(slotAt, if slot.isSome: uint8(slot.get) else: noSlot)

method nameSlot(shelf: OriginalShelf; slot: SlotNumber; name: string) =
  shelf.computer.memory.writeBytes(nameAt(slot), name.encode & "\0")

method keepLeagues(shelf: OriginalShelf; leagues: set[Country]) =
  shelf.computer.memory.writePlayedLeagues(leagues)
  shelf.computer.memory.write(priceLevelAt, 1.0)

method beginLoading(shelf: OriginalShelf; isNew: bool) =
  let memory = shelf.computer.memory
  memory.write(stepCountAt, if isNew: stepsForNew else: stepsForSaved)
  if isNew: memory.write(isNewAt, 1'u8)
  memory.write(stepsDoneAt, 0'i32)

proc run(shelf: OriginalShelf; loading: Loading; slot: SlotNumber) =
  ## Call a routine as the original does: with the slot or none, and with how to load.
  let first = if loading.takesSlot: int(slot) else: 0
  shelf.computer.call(loading.routine, {eax: first, edx: loading.mode.get(0)})

method load(shelf: OriginalShelf; slot: SlotNumber; step: LoadingStep) =
  for loading in creation[step]: shelf.run(loading, slot)

method restore(shelf: OriginalShelf; slot: SlotNumber) =
  for loading in restoration: shelf.run(loading, slot)

method delete(shelf: OriginalShelf; slot: SlotNumber) =
  shelf.computer.call(deleteSlot, {eax: int(slot)})
  shelf.nameSlot(slot, "Unused Game #" & $slot)
  shelf.computer.call(writeSlotNames, noRegisters)
