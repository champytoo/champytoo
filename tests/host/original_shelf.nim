## The games on disk, for as long as the original has the one that is played in its memory.

import std/options
import mode/game_shelf
import original_saves/[addresses, original_memory, sentences]
import sim/[bugs, games]
import ui/page
import io/[official_files, texts]
import computer, creation_bridge, first_competitions_bridge, first_day_bridge, history_files,
    live_game, pitch_tables, saving_bridge, slot_index, slot_storage
from sim/impression import misjudge

type
  OriginalShelf = ref object of GameShelf
    computer: Computer
    keptBugs: set[Bug]

const
  folderAt = 0x8BC578'u32.listed
  mostFolderLetters = 0x4F
  topFolder = "C:\\"
  slotAt = 0xA44977'u32.listed
  noSlot = 99'u8
  priceLevelAt = 0x8BC5C8'u32.listed ## what all prices are multiplied by: 1.0 in every game
  titleColorsAt = [0xA3AF98'u32.listed, 0xA3AF96'u32.listed]
  settingUpAt = 0xA44965'u32.listed
  gameStartedAt = 0xA44960'u32.listed ## the main loop looks at these two
  dayDoneAt = 0xA4495C'u32.listed
  isNewAt = 0xA4496A'u32.listed ## some competitions are drawn otherwise in the first season

proc newShelf*(computer: Computer; keptBugs: set[Bug]): GameShelf =
  OriginalShelf(computer: computer, keptBugs: keptBugs)

proc readCommentary(computer: Computer) =
  computer.memory.loadCommentary(computer.readOfficial(commentaryFile))

method beginStart(shelf: OriginalShelf) =
  let memory = shelf.computer.memory
  for i, color in [titleColors.text, titleColors.background]:
    memory.write(titleColorsAt[i], uint16(color))
  memory.write(settingUpAt, 1'u8)

method changeFolder(shelf: OriginalShelf; folder: string) =
  let bytes = folder.encode
  shelf.computer.memory.writeBytes(folderAt, bytes[0 ..< min(bytes.len, mostFolderLetters)] & "\0")

method readShared(shelf: OriginalShelf) =
  let computer = shelf.computer
  shelf.changeFolder(topFolder)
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

method readSlots(shelf: OriginalShelf): Slots =
  result = default(Slots)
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
  if isNew: shelf.computer.memory.write(isNewAt, 1'u8)

method load(shelf: OriginalShelf; slot: SlotNumber; step: LoadingStep) =
  let computer = shelf.computer
  case step
  of loadCompetitions: computer.loadCompetitions
  of loadTeams:
    computer.loadTeams(mixesUpClubs = mixedUpClubs in shelf.keptBugs)
    computer.loadPastFinals(mixesUpClubs = mixedUpClubs in shelf.keptBugs)
  of loadPlayers: computer.loadPlayers
  of loadManagers: computer.loadManagers(mixesUpDates = mixedUpStartDates in shelf.keptBugs)
  of loadNames: computer.loadExtraNames
  of loadFacts: computer.createEmpty(matchFacts, slot)
  of loadClubHistories: computer.createEmpty(clubHistories, slot)
  of loadPlayerHistories:
    computer.createCareers(slot, losesSingleNames = lostCareers in shelf.keptBugs,
                           keepsWrongYears = wrongCareerYears in shelf.keptBugs)
  of loadManagerHistories: computer.createEmpty(managerHistories, slot)
  of loadCommentary: computer.readCommentary
  of beginGame:
    computer.beginGame(misjudge(forgottenPrime in shelf.keptBugs, ignoredSkills in shelf.keptBugs),
                       overflowsDemands = overflowingDemands in shelf.keptBugs)

method restore(shelf: OriginalShelf; slot: SlotNumber) =
  let computer = shelf.computer
  computer.restoreSlot(slot)
  computer.findKnownTeams(mixesUpClubs = mixedUpClubs in shelf.keptBugs)
  if forgottenRecordTransfer in shelf.keptBugs: computer.forgetDearestTransfer
  computer.readCommentary

method delete(shelf: OriginalShelf; slot: SlotNumber) =
  shelf.computer.deleteSlot(slot)
  shelf.computer.deleteHistories(slot)
  shelf.nameSlot(slot, slot.unusedName)
  shelf.computer.saveSlotNames
