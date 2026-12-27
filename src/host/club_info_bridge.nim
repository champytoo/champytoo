## The pages about what clubs have done, in the place of the original's.

import ../mode/club_info
import ../sim/[club_history, games]
import ../ui/display
import club_records_bridge, computer, fixes, guest_memory, layout, live_game, live_records,
    live_tables, processor, stand_ins

type OriginalArchive = ref object of ClubArchive
  computer: Computer

const
  clubInfoAt* = 0x79174'u32
  pickPhoto = 0x79834'u32
  loadSeasons = 0x3BF80'u32 ## of a club, from the file of a slot
  slotAt = 0xA44977'u32.listed

proc newClubArchive*(computer: Computer): ClubArchive = OriginalArchive(computer: computer)

method choosePhoto(archive: OriginalArchive; club: ClubId) =
  archive.computer.call(pickPhoto, {eax: int(club)})

method noteBest(archive: OriginalArchive; club: ClubId) = archive.computer.noteBest(club)

method readGame(archive: OriginalArchive): Game = archive.computer.memory.readGame

method openHistory(archive: OriginalArchive; club: ClubId) =
  let computer = archive.computer
  computer.call(loadSeasons, {eax: int(computer.memory.read(slotAt, int8)), edx: int(club)})

method readHistory(archive: OriginalArchive; club: ClubId): ClubHistory =
  let memory = archive.computer.memory
  result.seasons = memory.readSeason(club) & memory.readPastSeasons
  result.best = memory.readBest(club)
  for id in memory.readGame.competitions.ids:
    if club in memory.readEntrants(id): result.entered.add id
  for book in result.seasons & result.best:
    for names in book.holders:
      for number in [names.first, names.second]:
        if number notin result.names: result.names[number] = memory.readRecordName(number)

proc showClubInfo*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take these pages over from now on.
  computer.standInFor(clubInfoAt, proc (computer: Computer; registers: Registers): int32 =
    display.showClubInfo(computer.newClubArchive, ClubId(registers.readShort(eax)),
                         forgetsJuly = forgottenJuly in keptBugs))
