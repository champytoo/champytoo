## What the pages about a competition show, in the original's memory, and what they lead to.

import std/[algorithm, options]
import ../mode/[competition_info, fixture_office]
import ../sim/[club_tables, competition_past, cup_draws, european_places, games]
import ../ui/page
import best_players_bridge, club_tables_bridge, computer, european_places_bridge, guest_memory,
    layout, live_draws, live_game, live_tables, original_fixture_office, processor, tables_bridge

type OriginalCompetitionArchive = ref object of CompetitionArchive
  computer: Computer

const
  photoAt = 0x10'u32 ## the name of a file; empty if any photo will do
  finalsAt = 0x5D4'u32
  mostFinals = 20
  finalSize = 8
  (hostAt, winnerAt, runnerUpAt, isSharedAt) = (1'u32, 3'u32, 5'u32, 7'u32)
  firstYear = 1900
  openCompetitions = 0xA4495E'u32.listed ## how many of their pages are open
  anyClub = -1

proc newCompetitionArchive*(computer: Computer): CompetitionArchive =
  OriginalCompetitionArchive(computer: computer, fixtures: computer.newFixtureOffice)

func readFinal(memory: GuestMemory; start: Address): PastFinal =
  func readTeam(offset: uint32): Option[ClubId] =
    let number = memory.read(start + offset, int16)
    if number >= 0: some(ClubId(number)) else: none(ClubId)
  PastFinal(year: firstYear + int(memory.read(start, uint8)), host: readTeam(hostAt),
            winner: readTeam(winnerAt), runnerUp: readTeam(runnerUpAt),
            isShared: memory.read(start + isSharedAt, uint8) != 0)

method readGame(archive: OriginalCompetitionArchive): Game = archive.computer.memory.readGame

method photoOf(archive: OriginalCompetitionArchive; id: CompetitionId): Photo =
  Photo(file: archive.computer.memory.readText(id.placeOf.address + photoAt), isAlwaysShown: true)

method countOpen(archive: OriginalCompetitionArchive; isOneMore: bool) =
  let memory = archive.computer.memory
  let count = memory.read(openCompetitions, uint8)
  memory.write(openCompetitions, if isOneMore: count + 1 else: count - 1)

method readTies(archive: OriginalCompetitionArchive; id: CompetitionId): seq[Tie] =
  archive.computer.memory.readTies(id)

method readSeeds(archive: OriginalCompetitionArchive; id: CompetitionId): seq[Seed] =
  ## If the first two are the same team, the seeds are not known yet.
  result = archive.computer.memory.readSeedGroups(id)
  if result.len > 1 and result[0].team == result[1].team: result.setLen(0)

method readFinals(archive: OriginalCompetitionArchive; id: CompetitionId): seq[PastFinal] =
  ## A year of 0 ends the list.
  let memory = archive.computer.memory
  for i in 0 ..< mostFinals:
    let start = id.placeOf.address + finalsAt + uint32(i * finalSize)
    if memory.read(start, uint8) == 0: return
    result.add memory.readFinal(start)

method readCountries(archive: OriginalCompetitionArchive): seq[EuropeanCountry] =
  let memory = archive.computer.memory
  for country in memory.readCountries(memory.readGame):
    if country.places > 0: result.add country
  result.sort(proc (one, other: EuropeanCountry): int = cmp(one.rank, other.rank))

method hasTables(archive: OriginalCompetitionArchive; id: CompetitionId): bool =
  ## As long as nobody was put in, all lines have the same team.
  let lines = archive.computer.memory.readTable(id).lines
  lines.len > 1 and lines[0].club != lines[1].club

method showTables(archive: OriginalCompetitionArchive; id: CompetitionId) =
  archive.computer.call(tablePageAt, {eax: int(id), edx: anyClub})

method showPlayers(archive: OriginalCompetitionArchive; id: CompetitionId) =
  archive.computer.call(playerTablesAt, {eax: int(id)})

method showClubs(archive: OriginalCompetitionArchive; id: CompetitionId; kind: ClubTableKind) =
  archive.computer.call(clubTablesAt, {eax: int(id), edx: ord(kind)})
