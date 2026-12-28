## Playoffs after seasons that chance has made up: the same clubs meet on the same days as in the
## original, and the same ones go up, go down or are champions.

import std/[options, os, sequtils]
import host/[computer, cups_bridge, live_draws]
import original_saves/[addresses, game_reader, original_memory]
import sim/[calendar, cup_draws, group_stages, playoffs, random, season_days]
import sim/games except Player
import io/[game_files, official_files]
import mode/[competition_office, competitions_today, playoffs]
import offices/[doors, own_competition_office]
import ui/game_fonts
import world/[calendars, creation]
import filled_tables, leagues, pairs, player, quiet_display, states, suites

const
  todayAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  competitionsAt = 0x172D08'u32
  competitionSize = 0x7D4
  lastMatchAt = 0x5D1'u32
  orderTablesAt = 0x6A028'u32
  lastLeagueDay = Date(year: 1998, month: 5, day: 4)
  nextSunday = Date(year: 1998, month: 5, day: 10)
  season = 1997
  timesEach = 4 ## each in a game of its own, as clubs change their divisions

type Play = object
  ## A routine that holds playoffs of some divisions.
  address: Address
  cup: FamousCompetition
  divisions: seq[FamousCompetition]
  decider: Option[DeciderPlan]
  isInGroups: bool ## so that the draw is all that it does

func listPlays(): seq[Play] =
  result = @[]
  for (address, plan) in playoffRoutines:
    result.add Play(address: address, cup: plan.cup, divisions: plan.divisions)
  for (address, plan) in deciderRoutines:
    result.add Play(address: address, cup: plan.cup, divisions: @[plan.league],
                    decider: some(plan))
  for (address, plan) in groupPlayoffRoutines:
    result.add Play(address: address, cup: plan.cup, divisions: plan.divisions, isInGroups: true)

proc write(memory: OriginalMemory; places: openArray[Address]; date: Date) =
  for i, part in [date.day, date.month, date.year - 1900]: memory.write(places[i], uint8(part))

proc endLeagues(memory: OriginalMemory; play: Play) =
  ## The last matches were yesterday, and if two clubs can be tied then they are.
  let game = memory.readGame
  for name in play.divisions:
    let start = (competitionsAt + uint32(int(game.famous[name]) * competitionSize)).listed
    memory.write([start + lastMatchAt, start + lastMatchAt + 1, start + lastMatchAt + 2],
                 lastLeagueDay)
  if play.decider.isSome:
    let division = game.famous[play.decider.get.league]
    var table = memory.readTable(division)
    let line = play.decider.get.upperLine(table)
    for tied in [line, line + 1]: table.lines[tied].fate = inPlayoffs
    memory.writeTable(division, 0, table)

proc playRound(memory: OriginalMemory; cup: CompetitionId; random: var Random) =
  ## Chance decides who wins.
  var ties = memory.readTies(cup)
  for tie in ties.mitems:
    if random.below(2) == 0: swap(tie.home, tie.away)
    tie.away.team = none(ClubId)
  memory.storeTies(cup, ties)

proc playOff(pair: Pair; play: Play; seed: int) =
  ## From the first day of a season until the playoffs after it are settled.
  let both = [pair.original.computer.memory, pair.port.computer.memory]
  let cup = both[0].readGame.famous[play.cup]
  proc goThrough(address: Address; date: Date) =
    let where = $play.cup & " " & $seed & " on " & $date
    for memory in both: memory.write(todayAt, date)
    var isOver = pair.begin(address, [], where).isSome
    while not isOver: isOver = pair.press(doneControl, where).isSome
    if both[0].readTies(cup) != both[1].readTies(cup):
      raise newException(Mismatch, where & ": other ties")
  goThrough(play.address, seasonStart.dateIn(season))
  for memory in both: memory.fillIn(seed, isOver = true)
  goThrough(orderTablesAt, lastLeagueDay)
  for memory in both: memory.endLeagues(play)
  goThrough(play.address, lastLeagueDay.dayAfter)
  if play.isInGroups: return
  if both[0].readTies(cup).len == 0: raise newException(Mismatch, "nobody plays")
  var random = Random(state: uint32(seed))
  while true:
    let before = both[0].readGame.competitions[cup].lastMatch.get
    var once = random
    both[1].playRound(cup, once)
    both[0].playRound(cup, random)
    goThrough(play.address, before.nextWorkingDay)
    if both[0].readGame.competitions[cup].lastMatch.get == before: break

suite "playoffs":
  for (countries, cups) in [
      ({england, scotland, germany}, {englishPlayoffs, scottishPlayoffs}),
      ({france, italy, spain}, {italianChampionshipPlayoff, italianRelegationPlayoff}),
      ({netherlands, belgium, portugal},
       {portugueseChampionshipPlayoff, dutchPlayoffs, belgianPlayoffs})]:
    test "end the same for " & $countries:
      let path = countries.seasonsFolder / "1997-12"
      if fileExists(path):
        for play in listPlays():
          if play.cup notin cups: continue
          for seed in 1 .. timesEach:
            let pair = newLeaguePair(path)
            pair.playOff(play, seed)
            pair.compareLeagues
      else: skip()

suite "a match for the title or against relegation":
  test "takes place in a game that was created without the original":
    let world = create(NewWorld(leagues: {italy}, random: Random(state: 5),
                                readOfficial: openOfficial(gameFolder)))
    let display = newQuietDisplay(openGameFiles(gameFolder).readGameFonts.measure)
    let office = world.newCompetitionOffice(display, newDoors())
    office.playToday(display) # which begins the season
    world.game.today = some(lastLeagueDay.dayAfter)
    for plan in deciderPlans:
      if plan.league != italianFirst: continue
      let (cup, league) = (world.game.famous[plan.cup], world.game.famous[plan.league])
      world.game.competitions[league].lastMatch = some(lastLeagueDay)
      template table: untyped = world.campaigns[league].tables[0]
      template lines: untyped = table.lines
      for line in lines.mitems: line.played = table.matches
      let line = plan.upperLine(table)
      for tied in [line, line + 1]: lines[tied].fate = inPlayoffs
      office.holdDecider(display, plan)
      let fixtures = world.calendar.fixturesOn(nextSunday).filterIt(it.competition == cup)
      check fixtures.len == 1 and fixtures[0].teams == [lines[line].club, lines[line + 1].club]
