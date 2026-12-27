## The tables of best players, in the place of the original's.

import ../mode/[best_players as pages, front_office]
import ../sim/[best_players, careers, games]
import ../ui/display
import careers_bridge, computer, fixes, guest_memory, live_game, live_records, live_tables,
    original_front_office, processor, stand_ins

const
  playerTablesAt* = 0x5E120'u32
  playerTableAt* = 0x5E254'u32

proc readLeagueSeasons(computer: Computer; league: CompetitionId): seq[PlayerSeason] =
  ## What everybody has done in a league, for whichever of its clubs. The season of a player at the
  ## present club is counted anew.
  let memory = computer.memory
  let game = memory.readGame
  let teams = memory.readEntrants(league)
  for id in game.players.ids:
    if not memory.isEntered(id, league): continue
    let career = computer.readCareer(id)
    result.add (id, career.sumSeason(game.season, teams))
    var player = game.players[id]
    player.season = career.sumSeason(game.season, [player.playsFor])
    memory.writePlayer(id, player)

proc readSeasons(computer: Computer; competition: CompetitionId): seq[PlayerSeason] =
  let game = computer.memory.readGame
  func total(record: PlayingRecord): PlayingRecord =
    ## Nobody counts the points of players for these matches.
    result = record
    result.discipline = record.countDiscipline
  case game.competitions[competition].kind
  of league: result = computer.readLeagueSeasons(competition)
  of domesticCup: discard # nobody writes down what they do there
  of european:
    for id, player in game.players: result.add (id, player.europeanSeason.total)
  of international:
    for id, player in game.players: result.add (id, player.nationalSeason.total)

proc countTooFew(memory: GuestMemory; competition: CompetitionId): int =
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
  computer.standInFor(playerTablesAt, proc (computer: Computer; registers: Registers): int32 =
    office.showPlayerTables(CompetitionId(registers.readByte(eax)), findSeasons))
  computer.standInFor(playerTableAt, proc (computer: Computer; registers: Registers): int32 =
    office.showPlayerTable(CompetitionId(registers.readByte(eax)),
                           PlayerTable(registers.readByte(edx)), findSeasons))
