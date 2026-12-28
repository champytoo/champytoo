## What boards think of managers, and how managers come and go, by the port's rules against the
## original's.

import std/[options, os]
import host/[boards_bridge, computer, layout, live_game, live_jobs, processor]
import original_saves/original_memory
import sim/[games, teams]
import sim/managers/boards
import countries, pairs, player, states, suites

const
  lastTicketsAt = 0x223'u32 ## the first amount of the last month, in the record of a club
  rules = [0x52A64'u32, 0x52B54'u32]
  arsenal = ClubId(592)
  person = HumanId(0)
  months = ["1997-08", "1998-01", "1998-05"]
  moods = [0, 1200, 2499, 2500, 3000, 3001, 3499, 4999, 5000, 6499, 6999, 7000, 7499, 8499, 8500,
           10000]
  budgets = [-9e6, -50_001.0, -50_000, 0, 2.5e6, 4.9e6, 5e6, 9.9e6, 1e7, 1.9e7, 2e7]

proc upset(memory: OriginalMemory) =
  ## Give each team another mood, and its manager another past.
  let game = memory.readGame
  for id, club in game.clubs:
    var other = club
    let number = int(id)
    other.confidence = number * 37 mod 9000 + 1
    other.pastConfidence = if number mod 3 == 0: number * 53 mod 9000 else: 0
    other.trust = 5000 + number * 11 mod 5000
    other.matchesToProve = number mod 90
    other.monthsInCharge = number * 7 mod 121
    other.cash = float(number mod 40) * 1.5e6 - 1e6
    memory.writeClub(id, other)
    if number mod 4 == 0: memory.noteAnswer(person, id, applied)

proc judgeAll(computer: Computer): seq[Note] =
  let game = computer.memory.readGame
  result = @[]
  for id, club in game.clubs:
    if club.manager.isNone: continue
    for rule in rules:
      result.add Note(what: club.englishLongName & rule.toListed.repr,
                      result: $(computer.call(rule, {eax: int(id)}) and 0xFFFF))

proc exchangeManagers(computer: Computer): seq[Note] =
  ## Let managers of many teams, clubs and countries, change places.
  const every = 3
  let game = computer.memory.readGame
  var last = none(tuple[team: ClubId, manager: ManagerId, isNational: bool])
  result = @[]
  for id, club in game.clubs:
    if club.manager.isNone or int(id) mod every != 0: continue
    computer.call(dismissAt, {eax: int(id)})
    if last.isSome and last.get.isNational == club.isNational:
      computer.call(engageAt, {eax: int(last.get.team), edx: int(club.manager.get)})
    last = some((id, club.manager.get, club.isNational))

proc tellAll(prepare: proc (memory: OriginalMemory; turn: int); team: proc (game: Game): ClubId;
             count: int) =
  ## Compare the page that a board shows, for many opinions.
  var pair = newPair(mainMenu, leadCountry)
  pair.ignoresAnswers = true
  let id = pair.original.computer.memory.readGame.team
  for turn in 0 ..< count:
    for player in [pair.original, pair.port]: prepare(player.computer.memory, turn)
    pair.begin(tellOpinionAt, {eax: int(id)}, "opinion " & $turn)
    pair.press(doneControl, "after opinion " & $turn)
  pair.close

suite "the boards of clubs and countries":
  test "are as content as in the original, and want as much":
    for month in months:
      let pair = newPair(seasonFolder / month, upset)
      pair.doBoth(judgeAll)
      pair.close

  test "are never content with a country's manager who has too many matches left to prove himself":
    let pair = newPair(seasonFolder / "1998-05", upset)
    let computer = pair.original.computer
    let game = computer.memory.readGame
    var overflows = 0
    for id, club in game.clubs:
      if club.manager.isNone: continue
      let security = int(cast[int16](computer.call(rules[0], {eax: int(id)}) and 0xFFFF))
      check game.security(id, overflows = true) == security
      if security < 0: inc overflows
    check overflows > 0
    pair.close

  test "take managers on and dismiss them as in the original":
    for state in [mainMenu.makePath, seasonFolder / "1998-01", seasonFolder / "1998-05"]:
      let pair = newPair(state, upset) # nobody plays in the recorded season
      pair.doBoth(exchangeManagers)
      pair.compareEverything

  test "say what they think of a club's manager and of its money":
    tellAll(proc (memory: OriginalMemory; turn: int) =
              var club = memory.readClub(arsenal)
              club.confidence = moods[turn mod moods.len]
              (club.pastConfidence, club.trust) = (0, 0)
              club.cash = budgets[turn mod budgets.len]
              memory.writeClub(arsenal, club)
              var manager = memory.readManager(club.manager.get)
              manager.reputation = turn # a better known one is always liked
              memory.writeManager(club.manager.get, manager)
              memory.write(arsenal.placeOf.address + lastTicketsAt, float64(turn mod 3 - 1) * 1e6),
            proc (game: Game): ClubId = arsenal, 24)

  test "say what they think of a country's manager":
    tellAll(proc (memory: OriginalMemory; turn: int) =
              let id = memory.readGame.findCountry
              var country = memory.readClub(id)
              country.confidence = moods[turn]
              (country.pastConfidence, country.trust) = (0, 0)
              memory.writeClub(id, country),
            findCountry, moods.len)
