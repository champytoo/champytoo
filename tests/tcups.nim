## The domestic cups by the port's rules: from the first draw to the last, the same teams meet on
## the same days as in the original, and the same people hear of it.

import std/[options, os]
import host/[computer, cups_bridge, guest_memory, layout, live_draws, live_game, live_random]
import sim/[british_cups, calendar, cup_draws, cup_plans, random, super_cups]
import sim/games except Player
import filled_tables, leagues, pairs, player, states, suites

const
  todayAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  seasons = [{france, italy, spain}, {netherlands, belgium, portugal},
             {england, scotland, germany}]
  replaysInTen = 3

proc setToday(memory: GuestMemory; date: Date) =
  for i, part in [date.day, date.month, date.year - 1900]:
    memory.write(todayAt[i], uint8(part))

proc winBoth(memory: GuestMemory; league, cup: CompetitionId) =
  ## Let the champions have won the cup too, with a runner-up in the league that no order of the
  ## clubs would name.
  const
    (competitionsAt, competitionSize) = (0x172D08'u32, 0x7D4)
    (winnerAt, secondAt) = (0x5D7'u32, 0x5D9'u32)
  func placeOf(id: CompetitionId): Address =
    (competitionsAt + uint32(int(id) * competitionSize)).listed
  let winner = memory.readLastFinal(league)[0]
  memory.write(cup.placeOf + winnerAt, int16(winner))
  memory.write(league.placeOf + secondAt, int16(memory.readTable(league).lines[^1].club))

proc playRound(memory: GuestMemory; cup: CompetitionId; plan: CupPlan; random: var Random) =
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

proc sendToEurope(memory: GuestMemory; division: FamousCompetition) =
  ## Let a club of a lower division play in a European cup, which matters to two cups in England.
  let game = memory.readGame
  let cup = game.famous[uefaCup]
  memory.writeEntrants(cup, memory.readEntrants(cup) &
                            memory.readTable(game.famous[division]).lines[0].club)

proc goThrough(pair: Pair; address: Address; where: string) =
  ## Call a routine in both, and read all pages that it shows.
  var isOver = pair.begin(address, [], where).isSome
  while not isOver: isOver = pair.press(doneControl, where).isSome

proc playCup(pair: Pair; address: Address; plan: CupPlan; seed: int) =
  ## Run a cup on the days on which something is drawn, each time after a round is played.
  let memory = pair.original.computer.memory
  let cup = memory.readGame.famous[plan.cup]
  proc runOn(date: Date) =
    for player in [pair.original, pair.port]: player.computer.memory.setToday(date)
    pair.goThrough(address, $plan.cup & " on " & $date)
    if memory.readTies(cup) != pair.port.computer.memory.readTies(cup):
      raise newException(Mismatch, $plan.cup & " on " & $date & ": other ties")
    if memory.readRandom != pair.port.computer.memory.readRandom:
      raise newException(Mismatch, $plan.cup & " on " & $date & ": other random draws")
  let season = memory.readGame.season
  runOn(seasonStart.dateIn(season))
  if plan.start.isSome: runOn(plan.start.get.dateIn(season))
  if plan.groups.isSome:
    let rounds = memory.readGame.competitions[cup].rounds
    let days = [rounds[1].date.get.nextWorkingDay,
                memory.readGame.competitions[cup].lastMatch.get.nextWorkingDay]
    for i, day in days:
      for player in [pair.original, pair.port]:
        player.computer.memory.playGroups(cup, seed + i, isOver = i == days.high)
      runOn(day)
  var random = Random(state: uint32(seed))
  while true:
    let competition = memory.readGame.competitions[cup]
    let (round, rounds) = (competition.currentRound, competition.rounds)
    if round >= rounds.len or memory.readTies(cup).len == 0: break
    var once = random
    pair.port.computer.memory.playRound(cup, plan, once)
    memory.playRound(cup, plan, random)
    let last = if rounds[round].leg == firstLeg: round + 1 else: round
    runOn(rounds[last].date.get.nextWorkingDay)

suite "domestic cups":
  for countries in seasons:
    test "are drawn the same for " & $countries:
      let path = countries.seasonsFolder / "1998-07-16"
      if fileExists(path):
        let pair = newLeaguePair(path)
        if england in countries:
          for player in [pair.original, pair.port]:
            player.computer.memory.sendToEurope(englishThird)
        for i, (address, plan) in cupRoutines:
          if plan.country in countries: pair.playCup(address, plan, seed = i + 1)
        if england in countries:
          pair.playCup(leagueCupAt, planLeagueCup(inEurope = 0), seed = 1)
        pair.compareLeagues
      else: skip()

  for countries in seasons:
    test "open the season with the same super cups in " & $countries:
      let path = countries.seasonsFolder / "1998-07-16"
      if fileExists(path):
        for hasDouble in [false, true]:
          let pair = newLeaguePair(path)
          let game = pair.original.computer.memory.readGame
          for player in [pair.original, pair.port]:
            player.computer.memory.setToday(seasonStart.dateIn(game.season))
          for (address, cup) in superCupRoutines:
            let plan = cup.superCupFor(game.season)
            if plan.country notin countries: continue
            if hasDouble:
              for player in [pair.original, pair.port]:
                player.computer.memory.winBoth(game.famous[plan.league],
                                               game.famous[plan.nationalCup])
            pair.goThrough(address, $cup & (if hasDouble: " after a double" else: ""))
          pair.compareLeagues
      else: skip()
