## The cups for clubs of Europe by the port's rules: the same clubs come in, and the same teams meet
## on the same days as in the original.

import std/[options, os]
import host/[computer, cups_bridge, live_tables, processor]
import original_saves/[addresses, game_reader, original_memory]
import sim/european_cups
import sim/games except Player
import cup_days, leagues, pairs, player, states, suites, walks

proc sendOver(pair: Pair) =
  ## Let clubs that are out of the Champions League join the UEFA Cup. Matches do that.
  const losers = 8 .. 23
  for player in [pair.original, pair.port]:
    let memory = player.computer.memory
    let game = memory.readGame
    let cup = game.famous[uefaCup]
    let entrants = memory.readEntrants(game.famous[championsLeague])
    memory.writeEntrants(cup, memory.readEntrants(cup) & entrants[losers])

proc playEuropeanCups(pair: Pair; seed: int) =
  ## All begin on the same day, and look at who is in the others.
  let game = pair.original.computer.memory.readGame
  let start = seasonStart.dateIn(game.season)
  for (address, cup) in europeanCupRoutines:
    pair.runOn(address, game.famous[cup.plan.cup], $cup.plan.cup, start)
  for (address, cup) in {worldClubCupAt: worldClubCup, europeanSuperCupAt: europeanSuperCup}:
    pair.runOn(address, game.famous[cup], $cup, start)
    let last = pair.original.computer.memory.readGame.competitions[game.famous[cup]].lastMatch.get
    for date in [last, last.dayAfter, last.nextWorkingDay]:
      pair.runOn(address, game.famous[cup], $cup, date)
  pair.sendOver
  for i, (address, cup) in europeanCupRoutines: pair.playOn(address, cup.plan, seed + i)

proc letBannedWin(memory: OriginalMemory) =
  ## Let the club that is banned in 1998 have won two of the cups, and the champions the cups of
  ## their countries too.
  let game = memory.readGame
  for id, club in game.clubs:
    if club.englishShortName != "Anderlecht": continue
    for cup in [cupWinnersCup, uefaCup]: memory.setLastFinal(game.famous[cup], id)
  for country, cup in nationalCups:
    if not game.leagues[country].isPlayed: continue
    let champions = memory.readLastFinal(game.famous[topDivisions[country]])
    memory.setLastFinal(game.famous[cup], champions[0], champions[1])

proc runToEnd(player: player.Player; address: addresses.Address) =
  ## Call a routine, and read all pages that it shows.
  let isOver = new bool
  player.perform(proc () =
    discard player.computer.call(address, {eax: 0})
    isOver[] = true)
  while not isOver[]: player.press(doneControl)

proc appointPeople(memory: OriginalMemory) =
  ## Let people lead the last champions of the first countries, who are in the Champions League.
  let game = memory.readGame
  var number = 0
  for country, division in topDivisions:
    if game.leagues[country].isPlayed:
      memory.appoint(memory.readLastFinal(game.famous[division])[0], number)
      inc number

type Case = tuple
  countries: set[Country]
  snapshot: string
  season: int
  isBannedHolder: bool

const cases: seq[Case] = @[
  ({england, scotland, germany}, "1997-07", 1997, false),
  ({netherlands, belgium, portugal}, "1997-07", 1997, false),
  ({netherlands, belgium, portugal}, "1998-07-16", 1998, true),
  ({france, italy, spain}, "1998-07-16", 1998, true),
  ({england, scotland, germany}, "1998-07-16", 1999, false),
  ({england, scotland, germany}, "1999-07-16", 2000, true)]

suite "European cups":
  for i, (countries, snapshot, season, isBannedHolder) in cases:
    test "are the same for " & $countries & " in " & $season &
        (if isBannedHolder: " with holders who cannot take part" else: ""):
      let path = countries.seasonsFolder / snapshot
      if fileExists(path):
        let pair = newLeaguePair(path)
        for player in [pair.original, pair.port]:
          player.setSeason(season)
          player.computer.memory.appointPeople
          if isBannedHolder: player.computer.memory.letBannedWin
        pair.playEuropeanCups(seed = 3 * i + 1)
        pair.compareLeagues
      else: skip()

  test "do without a holder who is banned":
    let path = {netherlands, belgium, portugal}.seasonsFolder / "1998-07-16"
    if fileExists(path):
      let pair = newLeaguePair(path, keptBugs = {})
      pair.original.close # it would never come to an end
      let memory = pair.port.computer.memory
      let game = memory.readGame
      pair.port.setSeason(1998)
      memory.letBannedWin
      let banned = memory.readLastFinal(game.famous[uefaCup])[0]
      memory.setLastFinal(game.famous[championsLeague], banned)
      for (address, cup) in europeanCupRoutines:
        pair.port.runToEnd(address)
        let entrants = memory.readEntrants(game.famous[cup.plan.cup])
        check entrants.len == cup.plan.teams
        check banned notin entrants
      pair.port.close
    else: skip()
