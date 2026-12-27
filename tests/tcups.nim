## The domestic cups by the port's rules: from the first draw to the last, the same teams meet on
## the same days as in the original, and the same people hear of it.

import std/[options, os]
import host/[computer, cups_bridge, guest_memory, layout, live_draws, live_game, live_random]
import sim/[calendar, cup_draws, cup_plans, random]
import sim/games except Player
import leagues, pairs, player, states, suites

const
  todayAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  seasons = [{france, italy, spain}, {netherlands, belgium, portugal},
             {england, scotland, germany}]
  replaysInTen = 3

proc setToday(memory: GuestMemory; date: Date) =
  for i, part in [date.day, date.month, date.year - 1900]:
    memory.write(todayAt[i], uint8(part))

proc playRound(memory: GuestMemory; cup: CompetitionId; random: var Random) =
  ## Chance decides who wins, and which matches have to be replayed.
  var ties = memory.readTies(cup)
  for tie in ties.mitems:
    if random.below(2) == 0: swap(tie.home, tie.away)
    tie.home.other = none(ClubId)
    if random.below(10) >= replaysInTen: tie.away.team = none(ClubId)
  memory.storeTies(cup, ties)

proc playCup(pair: Pair; address: Address; plan: CupPlan; seed: int) =
  ## Run a cup on the days on which something is drawn, each time after a round is played.
  let memory = pair.original.computer.memory
  let cup = memory.readGame.famous[plan.cup]
  proc runOn(date: Date) =
    for player in [pair.original, pair.port]: player.computer.memory.setToday(date)
    pair.begin(address, [], $plan.cup & " on " & $date)
    if memory.readTies(cup) != pair.port.computer.memory.readTies(cup):
      raise newException(Mismatch, $plan.cup & " on " & $date & ": other ties")
    if memory.readRandom != pair.port.computer.memory.readRandom:
      raise newException(Mismatch, $plan.cup & " on " & $date & ": other random draws")
  let season = memory.readGame.season
  runOn(seasonStart.dateIn(season))
  if plan.start.isSome: runOn(plan.start.get.dateIn(season))
  var random = Random(state: uint32(seed))
  while true:
    let competition = memory.readGame.competitions[cup]
    let (round, rounds) = (competition.currentRound, competition.rounds)
    if round >= rounds.len or memory.readTies(cup).len == 0: break
    var once = random
    pair.port.computer.memory.playRound(cup, once)
    memory.playRound(cup, random)
    let last = if rounds[round].leg == firstLeg: round + 1 else: round
    runOn(rounds[last].date.get.nextWorkingDay)

suite "domestic cups":
  for countries in seasons:
    test "are drawn the same for " & $countries:
      let path = countries.seasonsFolder / "1998-07-16"
      if fileExists(path):
        let pair = newLeaguePair(path)
        for i, (address, plan) in cupRoutines:
          if plan.country in countries: pair.playCup(address, plan, seed = i + 1)
        pair.compareLeagues
      else: skip()
