## A cup from the first draw to the final, in the original and by the port's rules, with results
## that chance makes up.

import std/options
import host/[computer, live_draws, live_fixtures, live_tables, processor]
import original_saves/[addresses, game_reader, original_memory, random_reader]
import sim/[competition_past, cup_draws, cup_plans, random, season_days]
import sim/games except Player
import filled_tables, known_runs, pairs, player

export live_draws, season_days

const
  todayAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  weekdayAt = 0xA44970'u32.listed ## 1 is Sunday
  replaysInTen = 3

proc setToday*(memory: OriginalMemory; date: Date) =
  for i, part in [date.day, date.month, date.year - 1900]:
    memory.write(todayAt[i], uint8(part))
  memory.write(weekdayAt, uint8(ord(date.weekday) + 1))

proc setLastFinal*(memory: OriginalMemory; cup: CompetitionId; winner = ClubId(-1);
                    second = ClubId(-1)) =
  ## Change who won a competition the last time, or who was second.
  const
    (competitionsAt, competitionSize) = (0x172D08'u32, 0x7D4)
    (winnerAt, secondAt) = (0x5D7'u32, 0x5D9'u32)
  let start = (competitionsAt + uint32(int(cup) * competitionSize)).listed
  if int(winner) >= 0: memory.write(start + winnerAt, int16(winner))
  if int(second) >= 0: memory.write(start + secondAt, int16(second))

proc setSeason*(player: player.Player; season: int) =
  ## Let it be the first day of a season that begins in another year, before any match is arranged.
  const
    seasonAt = 0xA44975'u32.listed
    listWeekdays = 0x3506C'u32 ## of a year from today on
  let memory = player.computer.memory
  let start = seasonStart.dateIn(season)
  memory.setToday(start)
  memory.clearCalendar
  memory.write(seasonAt, uint8(season - 1900))
  let computer = player.computer
  player.perform(proc () = discard computer.call(listWeekdays, {eax: 0}))

proc playRound(memory: OriginalMemory; cup: CompetitionId; plan: CupPlan; random: var Random) =
  ## Chance decides who wins, and which matches have to be replayed.
  var ties = memory.readTies(cup)
  if plan.drawRule == asPlanned:
    let teams = memory.readContenders(cup)
    for i, pairing in plan.pairings[memory.readGame.competitions[cup].currentRound]:
      ties[i] = Tie(home: teams[pairing[random.below(2)]])
  else:
    for tie in ties.mitems:
      if random.below(2) == 0: swap(tie.home, tie.away)
      tie.home.other = none(ClubId)
      if plan.isQuiet or random.below(10) >= replaysInTen: tie.away.team = none(ClubId)
  memory.storeTies(cup, ties)

proc goThrough*(pair: Pair; address: Address; where: string) =
  ## Call a routine in both, and read all pages that it shows.
  var isOver = pair.begin(address, [], where).isSome
  while not isOver: isOver = pair.press(doneControl, where).isSome

proc runOn*(pair: Pair; address: Address; cup: CompetitionId; name: string; date: Date) =
  ## Let a competition have a day, and compare who is in it, who meets whom, and the tables.
  let where = name & " on " & $date
  let memories = [pair.original.computer.memory, pair.port.computer.memory]
  for memory in memories: memory.setToday(date)
  pair.goThrough(address, where)
  proc expectSame[T](what: string; read: proc (memory: OriginalMemory): T) =
    let (expected, found) = (read(memories[0]), read(memories[1]))
    note($found)
    if expected != found:
      raise newException(Mismatch, where & ": other " & what & ": " & $expected & " and " & $found)
  expectSame("entrants", proc (memory: OriginalMemory): seq[ClubId] = memory.readEntrants(cup))
  expectSame("seeds", proc (memory: OriginalMemory): seq[Seed] = memory.readSeeds(cup))
  expectSame("ties", proc (memory: OriginalMemory): seq[Tie] = memory.readTies(cup))
  expectSame("tables", proc (memory: OriginalMemory): seq[LeagueTable] =
    result = @[]
    for group in 0 ..< memory.countGroups(cup): result.add memory.readTable(cup, group))
  expectSame("random draws", proc (memory: OriginalMemory): Random = memory.readRandom)

proc finishGroups(pair: Pair; address: Address; cup: CompetitionId; name: string; seed: int) =
  ## Play almost all matches in the groups, and then the last ones.
  let memory = pair.original.computer.memory
  let competition = memory.readGame.competitions[cup]
  let last = competition.lastMatch.get
  let next = if competition.kind == international: last.dayAfter else: last.nextWorkingDay
  for i, day in [last, next]:
    for player in pair.players:
      player.computer.memory.playGroups(cup, seed + i, isOver = i == 1)
    pair.runOn(address, cup, name, day)

proc playOn*(pair: Pair; address: Address; plan: CupPlan; seed: int) =
  ## Run a cup that has begun on the days on which something is drawn, each time after a round is
  ## played.
  let memory = pair.original.computer.memory
  let cup = memory.readGame.famous[plan.cup]
  var random = Random(state: uint32(seed))
  while true:
    let competition = memory.readGame.competitions[cup]
    let (round, rounds) = (competition.currentRound, competition.rounds)
    if round >= rounds.len or memory.readContenders(cup).len == 0: break
    if plan.areGroupsAt(round):
      pair.finishGroups(address, cup, $plan.cup, seed)
      continue
    if not pair.isAlone:
      var same = random
      pair.port.computer.memory.playRound(cup, plan, same)
    memory.playRound(cup, plan, random)
    let last = if rounds[round].leg == firstLeg: round + 1 else: round
    let day = if not plan.isQuiet: rounds[last].date.get.nextWorkingDay
              elif competition.kind == international: competition.lastMatch.get.dayAfter
              else: competition.lastMatch.get.nextWorkingDay
    pair.runOn(address, cup, $plan.cup, day.daysLater(ord(plan.lateRound == some(round))))

proc playCup*(pair: Pair; address: Address; plan: CupPlan; seed: int) =
  ## The same from the beginning of the season on.
  let game = pair.original.computer.memory.readGame
  proc runOn(day: SeasonDay) =
    pair.runOn(address, game.famous[plan.cup], $plan.cup, day.dateIn(game.season))
  runOn(seasonStart)
  if plan.start.isSome: runOn(plan.start.get)
  pair.playOn(address, plan, seed)
