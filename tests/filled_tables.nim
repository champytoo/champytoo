## Tables with results that chance has made up, for tests.

import std/[options, random, sequtils]
import host/live_tables
import original_saves/[addresses, game_reader, original_memory]
import sim/[named_values, tables]
import sim/games except Player

export live_tables, tables

const
  expectedPlacesAt = 0xA6'u32
  groupSize* = 4
  teamsLeftAt = 0x5D0'u32 ## in a competition
  competitionsAt = 0x172D08'u32
  competitionSize = 0x7D4

func isNear(random: var Rand; share: int): bool = random.rand(99) < share

proc drawBalance(random: var Rand; matches: int): Balance =
  ## The matches of a team at home, or away.
  result.won = random.rand(matches)
  result.drawn = random.rand(matches - result.won)
  result.lost = matches - result.won - result.drawn
  result.scored = random.rand(10 .. 12)
  result.conceded = random.rand(10 .. 12)

proc fillIn*(memory: OriginalMemory; seed: int; isOver: bool) =
  ## Give all leagues results that leave few things certain, or all of them. Many clubs have the
  ## same points.
  var random = initRand(seed)
  let game = memory.readGame
  for league in game.leagues:
    if not league.isPlayed: continue
    for division in league.divisions:
      var table = memory.readTable(division)
      let spread = random.sample([2, 5, 30])
      for i, line in table.lines.mpairs:
        line.fate = if random.isNear(20): undecidedYet.after(random.rand(ord(high(Fate))))
                    else: undecidedYet
        line.played = if isOver: table.matches else: table.matches - random.rand(3)
        line.points = max(0, 80 - i * spread div 3 - random.rand(spread))
        line.mutualPoints = 0
        for matches in 1 .. table.matches:
          line.positions[matches] = if matches > line.played: 0
                                    else: random.rand(1 .. table.lines.len)
        line.home = random.drawBalance(line.played div 2)
        line.away = random.drawBalance(line.played - line.played div 2)
        memory.write(line.club.placeOf.address + expectedPlacesAt + uint32(division),
                     int8(random.rand(1 .. table.lines.len)))
      table.news = newResults
      memory.writeTable(division, 0, table)

func listGroupStages*(game: Game): seq[CompetitionId] =
  ## The competitions with groups that are no leagues.
  let divisions = game.leagues.mapIt(it.divisions).concat
  result = @[]
  for id in game.competitions.ids:
    if game.competitions[id].groups > 0 and id notin divisions: result.add id

proc drawTeams(random: var Rand; game: Game; count: int): seq[ClubId] =
  ## The teams of the people who play, and others.
  for manager in game.managers.items:
    if manager.human.isNone: continue
    for team in [manager.club, manager.nationalTeam]:
      if team.isSome and team.get notin result and game.clubs[team.get].nation.isSome:
        result.add team.get
  random.shuffle(result)
  while result.len < count:
    let team = ClubId(random.rand(game.clubs.len - 1))
    if team notin result and game.clubs[team].nation.isSome: result.add team

proc fillGroups*(memory: OriginalMemory; stage: CompetitionId; seed: int) =
  ## Put teams into all groups, those of the people who play into the first, with other hopes each
  ## time.
  var random = initRand(seed)
  let game = memory.readGame
  let teams = random.drawTeams(game, groupSize * game.competitions[stage].groups)
  for group in 0 ..< game.competitions[stage].groups:
    var table = memory.readTable(stage, group)
    table.lines.setLen(groupSize)
    for i, line in table.lines.mpairs:
      line = Standing(club: teams[group * groupSize + i])
      memory.write(line.club.placeOf.address + expectedPlacesAt + uint32(stage),
                   int8(random.rand(groupSize)))
    memory.writeTable(stage, group, table)
  memory.write((competitionsAt + uint32(int(stage) * competitionSize)).listed + teamsLeftAt,
               random.sample([2'u8, 4, 8, 16, 32, 64]))

proc playGroups*(memory: OriginalMemory; stage: CompetitionId; seed: int; isOver: bool) =
  ## Give the teams in all groups results, but for one match each if it is not over.
  var random = initRand(seed)
  for group in 0 ..< memory.readGame.competitions[stage].groups:
    var table = memory.readTable(stage, group)
    for line in table.lines.mitems:
      line.played = if isOver: table.matches else: table.matches - 1
      line.home = random.drawBalance(line.played div 2)
      line.away = random.drawBalance(line.played - line.played div 2)
      line.points = random.rand(line.played * 3)
    table.news = newOrder
    memory.writeTable(stage, group, table)
