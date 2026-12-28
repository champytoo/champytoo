## The tables of best players, in the place of the original's.

import io/meanings
import mode/[best_players as pages, front_office]
import original_saves/[league_table_reader, original_memory]
import sim/[best_players, bugs, careers, games]
import ui/display
import careers_bridge, computer, live_game, live_records, original_front_office, processor,
    stand_ins

const
  playerTablesAt* = 0x5E120'u32
  playerTableAt* = 0x5E254'u32

proc readLeagueSeasons(computer: Computer; league: CompetitionId): seq[PlayerSeason] =
  ## What everybody has done in a league, for whichever of its clubs. The season of a player at the
  ## present club is counted anew.
  let memory = computer.memory
  let game = memory.readGame
  let teams = memory.readEntrants(league)
  result = @[]
  for id in game.players.ids:
    if not memory.isEntered(id, league): continue
    let career = computer.readCareer(id)
    result.add (id, career.sumSeason(game.season, teams))
    var player = game.players[id]
    player.season = career.sumSeason(game.season, [player.playsFor])
    memory.writePlayer(id, player)

proc readSeasons(computer: Computer; competition: CompetitionId): seq[PlayerSeason] =
  let game = computer.memory.readGame
  let kind = game.competitions[competition].kind
  if kind == league: computer.readLeagueSeasons(competition) else: game.listOutsideLeagues(kind)

proc countTooFew(memory: OriginalMemory; competition: CompetitionId): int =
  let lines = memory.readTable(competition).lines
  tooFewGames(memory.readCompetition(competition).kind,
              if lines.len == 0: 0 else: memory.readClub(lines[0].club).matchesPlayed)

proc showBestPlayers*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over from now on.
  let office = computer.newFrontOffice(display)
  office.writesWrongPlaces = wrongPlaceEndings in keptBugs
  proc findSeasons(competition: CompetitionId): auto {.gcsafe.} =
    computer.memory.markPlayers(@[])
    (computer.readSeasons(competition), computer.memory.countTooFew(competition))
  computer.standInFor(playerTablesAt, proc (computer: Computer; registers: Registers) =
    office.showPlayerTables(CompetitionId(registers.readByte(eax)), findSeasons))
  computer.standInFor(playerTableAt, proc (computer: Computer; registers: Registers) =
    office.showPlayerTable(CompetitionId(registers.readByte(eax)),
                           registers.readByte(edx).meaning(PlayerTable), findSeasons))
