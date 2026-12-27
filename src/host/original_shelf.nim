## The games on disk, for as long as the original has the one that is played in its memory.

import std/options
import ../mode/game_shelf
import ../sim/games
import ../ui/page
import ../io/texts
import computer, creation_bridge, first_day_bridge, fixes, guest_memory, history_files, layout,
    live_game, pitch_tables, processor, saving_bridge, slot_index, slot_storage

type
  OriginalShelf = ref object of GameShelf
    computer: Computer
    keptBugs: set[Bug]

const
  folderAt = 0x8BC578'u32.listed
  mostFolderLetters = 0x4F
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
  readFolderName = 0xBF577'u32
  createCompetitions = 0x37238'u32
  (fresh, again) = (1, 2)

proc newShelf*(computer: Computer; keptBugs: set[Bug]): GameShelf =
  OriginalShelf(computer: computer, keptBugs: keptBugs)

method beginStart(shelf: OriginalShelf) =
  let memory = shelf.computer.memory
  for i, color in [titleColors.text, titleColors.background]:
    memory.write(titleColorsAt[i], uint16(color))
  memory.write(settingUpAt, 1'u8)

method readShared(shelf: OriginalShelf) =
  let computer = shelf.computer
  computer.call(readFolderName, {eax: int(folderAt), edx: mostFolderLetters + 1})
  computer.memory.writePitch
  computer.restoreBestManagers
  computer.restoreSlotNames

method endStart(shelf: OriginalShelf) =
  let memory = shelf.computer.memory
  memory.noteSaved
  memory.write(gameStartedAt, 1'u8)
  memory.write(dayDoneAt, 0'u8)
  memory.write(settingUpAt, 0'u8)

method readFolder(shelf: OriginalShelf): string = shelf.computer.memory.readText(folderAt).decode

method changeFolder(shelf: OriginalShelf; folder: string) =
  let bytes = folder.encode
  shelf.computer.memory.writeBytes(folderAt, bytes[0 ..< min(bytes.len, mostFolderLetters)] & "\0")

method readSlots(shelf: OriginalShelf): Slots =
  for number, slot in result.mpairs:
    slot = Slot(name: shelf.computer.memory.readSlotName(number),
                isUsed: shelf.computer.isSlotUsed(number))

method choose(shelf: OriginalShelf; slot: Option[SlotNumber]) =
  shelf.computer.memory.write(slotAt, if slot.isSome: uint8(slot.get) else: noSlot)

method nameSlot(shelf: OriginalShelf; slot: SlotNumber; name: string) =
  shelf.computer.memory.writeSlotName(slot, name)

method keepLeagues(shelf: OriginalShelf; leagues: set[Country]) =
  shelf.computer.memory.writePlayedLeagues(leagues)
  shelf.computer.memory.write(priceLevelAt, 1.0)

method beginLoading(shelf: OriginalShelf; isNew: bool) =
  let memory = shelf.computer.memory
  memory.write(stepCountAt, if isNew: stepsForNew else: stepsForSaved)
  if isNew: memory.write(isNewAt, 1'u8)
  memory.write(stepsDoneAt, 0'i32)

method load(shelf: OriginalShelf; slot: SlotNumber; step: LoadingStep) =
  let computer = shelf.computer
  case step
  of loadCompetitions: computer.call(createCompetitions, {eax: 0, edx: fresh})
  of loadTeams:
    computer.loadTeams
    computer.call(createCompetitions, {eax: 0, edx: again}) # now that the teams have numbers
  of loadPlayers: computer.loadPlayers
  of loadManagers: computer.loadManagers(mixesUpDates = mixedUpStartDates in shelf.keptBugs)
  of loadNames: computer.loadExtraNames
  of loadFacts: computer.createEmpty(matchFacts, slot)
  of loadClubHistories: computer.createEmpty(clubHistories, slot)
  of loadPlayerHistories:
    computer.createCareers(slot, losesSingleNames = lostCareers in shelf.keptBugs)
  of loadManagerHistories: computer.createEmpty(managerHistories, slot)
  of loadCommentary: computer.loadCommentary
  of beginGame: computer.beginGame(forgetsPrime = forgottenPrime in shelf.keptBugs)

method restore(shelf: OriginalShelf; slot: SlotNumber) =
  let computer = shelf.computer
  computer.restoreSlot(slot)
  computer.findKnownTeams
  if forgottenRecordTransfer in shelf.keptBugs: computer.forgetDearestTransfer
  computer.loadCommentary

method delete(shelf: OriginalShelf; slot: SlotNumber) =
  shelf.computer.deleteSlot(slot)
  shelf.computer.deleteHistories(slot)
  shelf.nameSlot(slot, slot.unusedName)
  shelf.computer.saveSlotNames
