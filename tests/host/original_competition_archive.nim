## What the pages about a competition show, in the original's memory, and what they lead to.

import mode/[competition_info, fixture_office]
import original_saves/[addresses, european_points_reader, game_reader, league_table_reader,
                       original_memory, winner_reader]
import sim/[club_tables, competition_past, cup_draws, european_places, games]
import ui/page
import best_players_bridge, club_tables_bridge, computer, live_draws, original_fixture_office,
    processor, tables_bridge

type OriginalCompetitionArchive = ref object of CompetitionArchive
  computer: Computer

const
  openCompetitions = 0xA4495E'u32.listed ## how many of their pages are open
  anyClub = -1

proc newCompetitionArchive*(computer: Computer): CompetitionArchive =
  OriginalCompetitionArchive(computer: computer, fixtures: computer.newFixtureOffice)

method readGame(archive: OriginalCompetitionArchive): Game = archive.computer.memory.readGame

method photoOf(archive: OriginalCompetitionArchive; id: CompetitionId): Photo =
  Photo(file: archive.computer.memory.readRewards(id).photo, isAlwaysShown: true)

method countOpen(archive: OriginalCompetitionArchive; isOneMore: bool) =
  let memory = archive.computer.memory
  let count = memory.read(openCompetitions, uint8)
  memory.write(openCompetitions, if isOneMore: count + 1 else: count - 1)

method readTies(archive: OriginalCompetitionArchive; id: CompetitionId): seq[Tie] =
  archive.computer.memory.readTies(id)

method readSeeds(archive: OriginalCompetitionArchive; id: CompetitionId): seq[Seed] =
  archive.computer.memory.readKnownSeeds(id)

method readFinals(archive: OriginalCompetitionArchive; id: CompetitionId): seq[PastFinal] =
  archive.computer.memory.readFinals(id)

method readCountries(archive: OriginalCompetitionArchive): seq[EuropeanCountry] =
  let memory = archive.computer.memory
  memory.readRanking(memory.readGame)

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
