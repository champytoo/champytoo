## Calling up national squads by the port's rules against the original's.

import std/[options, os, strutils]
import host/[computer, fixes, fixtures_bridge, guest_memory, layout, live_game,
             national_squads_bridge, original, partial_game, processor]
import sim/games except Player
import sim/[call_ups, gatherings, teams]
import countries, pairs, player, states, suites

const
  # The pointer and what is below it: the port is done before the mouse button is let go, when the
  # original draws it anew.
  pointer = @[(videoWindow.toListed, 0x10000), (0xADFE58'u32, 0x110)]
  textAt = messagePlace
  (leastAt, daysAt, countAt) = (messagePlace + 0x500, messagePlace + 0x501, messagePlace + 0x502)
  mostText = 400
  twoNames = "Trinidad and Tobago" ## which the original takes for two opponents
  onlyChecks = 1
  beforeQualifiers = Date(year: 1997, month: 8, day: 10)
  dayAfterNaming = Date(year: 1997, month: 8, day: 12)
  seasonStart = Date(year: 1997, month: 7, day: 16)
  occasions = [("1997-08", beforeQualifiers), ("1997-10", Date(year: 1997, month: 10, day: 1)),
               ("1997-11", Date(year: 1997, month: 11, day: 5)),
               ("1998-05", Date(year: 1998, month: 5, day: 31))]

proc withdrawSome(pair: Pair) =
  ## Let some of those who are called up be injured, as the page of a player does it.
  const (every, daysOut) = (9, 60)
  for player in [pair.original, pair.port]:
    let memory = player.computer.memory
    let game = memory.readGame
    var number = 0
    for id, member in game.players:
      if member.callUp notin {inNationalTeam, inUnder21Team}: continue
      inc number
      if number mod every != 0: continue
      var injured = member
      injured.callUp = sentHomeInjured
      injured.daysInjured = daysOut
      memory.writePlayer(id, injured)
      for team, club in game.clubs:
        if game.isNational(team) and club.isInSquad(id):
          var other = memory.readClub(team)
          inc other.missing
          memory.writeClub(team, other)

proc visit(pair: var Pair; mode: int; where: string): int {.discardable.} =
  ## Go through all countries, and read what is said. Returns how many pages there were.
  pair.ignoresAnswers = true # only a byte of them means something
  var answer = pair.begin(visitCountriesAt, {eax: mode}, where)
  while answer.isNone:
    inc result
    answer = pair.press(doneControl, where)
  proc answered(player: Player): int32 = player.answer[].get and 0xFF
  check pair.port.answered == pair.original.answered

proc playDays(pair: var Pair; start: Date; count: int; where: string): int {.discardable.} =
  ## Some days of nothing but national squads.
  var date = start
  for _ in 1 .. count:
    pair.goTo(date)
    for mode in [onlyChecks, 0]: result += pair.visit(mode, where & ", " & $date)
    pair.withdrawSome
    date = date.dayAfter

proc findGatherings(computer: Computer): seq[Note] =
  ## What each national team has to do now.
  let memory = computer.memory
  let game = memory.readGame
  for id, club in game.clubs:
    if not game.isNational(id): continue
    memory.writeBytes(textAt, '\0'.repeat(mostText))
    let answer = computer.call(findGatheringAt, {eax: int(id), edx: int(textAt), ebx: int(leastAt),
                                                 ecx: int(daysAt)}, int(countAt))
    if twoNames in memory.readText(textAt): memory.writeBytes(textAt, '\0'.repeat(mostText))
    result.add Note(what: club.englishLongName,
                    result: $(answer and 0xFF) & memory.readBytes(leastAt, 3) &
                      memory.readBytes(textAt, mostText))

proc callUpAll(computer: Computer): seq[Note] =
  ## As at the start of a season, when nobody is told.
  const (days, count) = (10, 1)
  let game = computer.memory.readGame
  computer.memory.writeBytes(textAt, "\0")
  for id, club in game.clubs:
    if game.isNational(id) and not club.isUnder21:
      computer.call(callUpAt, {eax: int(id), edx: int(textAt), ebx: days, ecx: count})

suite "national squads":
  test "are for the next matches":
    for (month, date) in occasions:
      let pair = newPair(seasonFolder / month)
      pair.goTo(date)
      pair.doBoth(findGatherings)
      pair.close

  test "are named, and get others for those who withdraw":
    for (month, date) in occasions:
      var pair = newPair(seasonFolder / month)
      pair.playDays(date, 3, month)
      pair.compareEverything

  test "are named at the start of a season":
    let pair = newPair(mainMenu)
    pair.goTo(seasonStart)
    pair.doBoth(callUpAll)
    pair.compareEverything

  test "take players from the clubs that people lead, who are told":
    var pair = newPair(mainMenu)
    check pair.playDays(beforeQualifiers, 4, "Arsenal") > 0
    pair.compareEverything(pointer)

  test "are named by a person who leads a country":
    for (size, missing) in [(0, 0), (9, 0), (18, 0), (25, 0), (28, 0)]:
      var pair = newPair(mainMenu, leadCountry)
      pair.goTo(beforeQualifiers)
      pair.nameSquad(size, missing)
      for mode in [onlyChecks, 0]: check pair.visit(mode, $size) > 0 or size in 18 .. 25
      pair.goTo(dayAfterNaming)
      pair.withdrawSome
      pair.visit(0, $size & ", later")
      pair.compareEverything(pointer)

  test "leave the young players to clubs that need them":
    proc countBusy(keptBugs: set[Bug]): int =
      ## How many under 21 have a match of their club soon after that of their country.
      let player = restoreFrom(seasonFolder / "1997-08", OriginalOptions(keptBugs: keptBugs))
      player.computer.memory.goTo(beforeQualifiers)
      player.perform(proc () = player.computer.call(visitCountriesAt, {eax: 0}))
      let game = player.computer.memory.readGame
      let fixturesOn = player.computer.memory.newPartialGame.newFixtureReader(
        player.computer.memory, needsTeams = true)
      for id, member in game.players:
        if member.callUp != inUnder21Team or member.club.isNone: continue
        for team, other in game.clubs:
          if not (other.isUnder21 and other.isInSquad(id)): continue
          let match = game.findUnder21Match(team, fixturesOn)
          if game.findClubMatch(member.club.get, match.date, fixturesOn).isSoon: inc result
      player.original.close
    check countBusy({}) == 0
    check countBusy({wrongDayForUnder21}) > 0
