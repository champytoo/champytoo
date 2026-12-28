## The port's page of a manager's career against the original's.

import std/[options, sequtils]
import host/[computer, fraction_calls, manager_career_bridge, manager_careers, processor]
import original_saves/[addresses, game_reader, name_table, original_memory]
import sim/games except Player
import comparison, countries, pairs, player, states, suites, walks

type Fact = tuple[event: int, numbers: seq[float]]

const
  pageOpened: Part = (0xA06060'u32, 4) ## the time when that was, which can be a moment later
  (topics, previousPage, nextPage) = (10, 20, 21)
  seasonsBegunAt = 0xA44978'u32.listed
  yearAt = 0xA4496F'u32.listed

  jobs = @[(0, @[592.0, 0]), (0, @[592.0, -1]), (1, @[592.0]), (2, @[592.0])]
  places = @[(6, @[0.0, 1]), (6, @[0.0, 2]), (6, @[1.0, 3]), (6, @[2.0, 11]), (6, @[3.0, 24]),
             (6, @[0.0, 111]), (7, @[0.0]), (8, @[1.0]), (13, @[0.0]), (14, @[2.0]),
             (15, @[0.0]), (15, @[1234.0])]
  # A deal: the numbers of two names, the other club, how the player went and what was paid.
  deals = @[@[1.0, 2, 620, 0, 0, 0, 0], @[40.0, 50, 620, 1, 1_250_000, 0, 0],
            @[41.0, 51, 607, 2, 750_000, 1, 0], @[42.0, 52, 592, 3, 0, 0, 0],
            @[43.0, 53, 1843, 4, 0, 0, 0], @[44.0, 54, 1843, 5, 100, 1, 2],
            @[45.0, 55, 620, 0, 3000, 0, 1]]

proc note(player: Player; team: ClubId; facts: seq[Fact]) =
  ## Let the original write notes, some of them in later seasons.
  player.perform(proc () =
    let memory = player.computer.memory
    for i, (event, numbers) in facts:
      if i mod 4 == 3:
        memory.write(seasonsBegunAt, memory.read(seasonsBegunAt, uint8) + 1)
        memory.write(yearAt, memory.read(yearAt, uint8) + 1)
      var arguments = @[int(team), event]
      for number in numbers & newSeq[float](9 - numbers.len): arguments.add number.halves
      player.computer.call(noteInCareerAt, noRegisters, arguments))

proc read(manager: ManagerId; team: ClubId; facts: seq[Fact]; prepare = leadCountry) =
  ## Go through all pages about a manager.
  var pair = newPair(mainMenu, prepare)
  pair.ignoresAnswers = true
  if facts.len > 0: discard pair.act("notes", proc (player: Player) = player.note(team, facts))
  pair.begin(showCareerAt, {eax: int(manager)}, "the page")
  for topic in countdown(topics - 1, 0):
    let where = "topic " & $topic
    pair.press(topic, where)
    pair.press(previousPage, where & ", nothing before")
    if topic == 0 and facts.len > 0:
      for page in 1 .. facts.len div 15: pair.press(nextPage, where & ", next page")
      pair.press(nextPage, where & ", nothing after")
      pair.press(previousPage, where & ", back")
  pair.press(doneControl, "done")
  pair.compareEverything(pointerScratch & pageOpened)

proc findCups(game: Game): seq[Fact] =
  ## Each way to leave a cup or to go on.
  result = @[]
  for famous in [faCup, charityShield, worldCupQualifiers, europeanQualifiers, uefaCup,
                 championsLeague, scottishCup]:
    let cup = game.famous[famous]
    for round in 0 ..< game.competitions[cup].rounds.len:
      for event in [3, 4]: result.add (event, @[float(int(cup)), float(round)])
    result.add (5, @[float(int(cup))])

proc findForeignName(memory: OriginalMemory): int =
  ## The number of the first name with a letter that English does not have.
  result = 0
  while memory.readText(memory.readNameText(result)).allIt(it < '\x80'): inc result

proc findNamed(game: Game): ClubId =
  ## A team whose short name is another than its long one.
  for id, club in game.clubs:
    if club.manager.isSome and club.englishShortName != club.englishLongName: return id
  raise newException(KeyError, "there is no such team")

proc compareAll() =
  let memory = restore(mainMenu).computer.memory
  let game = memory.readGame
  let manager = game.clubs[arsenal].manager.get
  let foreign = float(memory.findForeignName)
  var players: seq[Fact] = @[(12, @[foreign, foreign, 620, 4, 0, 0, 0])]
  for deal in deals:
    for event in [11, 12]: players.add (event, deal)
  read(manager, arsenal, jobs & places & players)
  read(manager, arsenal, game.findCups)
  let nation = game.findCountry
  read(game.clubs[nation].manager.get, nation, jobs)
  let named = game.findNamed
  let team = float(int(named))
  read(game.clubs[named].manager.get, named,
       @[(0, @[team, 0.0]), (1, @[team]), (2, @[team]), (11, @[1.0, 2, team, 0, 100, 0, 0]),
         (12, @[1.0, 2, team, 5, 100, 0, 0]), (12, @[1.0, 2, team, 1, 100, 0, 0])])

proc compareOthers() =
  ## Those about whom nothing is known, with a club and without.
  let game = restore(mainMenu).computer.memory.readGame
  read(game.clubs[chelsea].manager.get, chelsea, @[])
  for id, manager in game.managers.items:
    if manager.club.isNone and manager.nationalTeam.isNone and manager.secondName != "":
      read(ManagerId(id), arsenal, @[])
      return

suite "the career of a manager":
  test "is told as in the original": compareAll()
  test "is as empty as in the original": compareOthers()
