## The jobs of managers from day to day, by the port's rules against the original's: who has to go,
## who comes, and what the people who play say to that.

import std/[options, os, sequtils, strutils]
import host/[clock, computer, disk, job_market_bridge, job_pause, live_game, live_jobs, original,
             processor, snapshot]
import original_saves/[addresses, original_memory]
import sim/games except Player
import sim/[bugs, teams]
import ui/board_news
import comparison, countries, pairs, player, states, suites, vacancies, walks

const
  dayCountAt = 0xA3AF7A'u32.listed
  careerFile = "mghist"
  (noControl, yesControl, elsewhere) = (0, 1, 2)
  person = HumanId(0)
  springDay = Date(year: 1998, month: 2, day: 10)
  lastOfMonth = Date(year: 1998, month: 2, day: 28)
  months = ["1997-08", "1997-11", "1998-02", "1998-06"]

proc newQuietPair(state: string; prepare: proc (memory: OriginalMemory) = nil): Pair =
  ## The original begins to choose a manager with the luck that is left on the stack from something
  ## else, until somebody can be asked. The port begins without any.
  const (beginsChoice, luckAt) = (0x50E6B'u32, 0x14'u32)
  result = newPair(state, prepare)
  result.ignoresAnswers = true
  result.original.computer.onReaching(beginsChoice, proc (computer: Computer) =
    computer.memory.write(computer.processor[esp] + luckAt, 0'u16))

proc newQuietPair(state: State; prepare: proc (memory: OriginalMemory) = nil): Pair =
  newQuietPair(state.makePath, prepare)

proc prepareDay(pair: Pair; date: Date; count: int) =
  pair.goTo(date)
  for player in [pair.original, pair.port]: player.computer.memory.write(dayCountAt, int16(count))

proc compareCareers(pair: Pair) =
  ## The files with the careers of managers have to be the same.
  proc listFiles(player: Player): seq[string] =
    player.computer.disk.writtenFiles.filterIt(careerFile in it)
  check pair.port.listFiles == pair.original.listFiles
  check pair.original.listFiles.len == 1
  for name in pair.original.listFiles:
    check pair.port.computer.disk.readWritten(name) == pair.original.computer.disk.readWritten(name)

proc passDay(pair: Pair; where: string; answers: seq[int] = @[]): int {.discardable.} =
  ## Let all boards decide, and read all that is said. There are answers for the first questions.
  ## Returns how many pages there were.
  var asked = 0
  var answer = pair.begin(passDayAt, [], where)
  result = 0
  while answer.isNone:
    var choice = doneControl
    if doneControl notin pair.original.controlNumbers:
      choice = if asked < answers.len: answers[asked] else: yesControl
      inc asked
    inc result
    answer = pair.press(choice, where & ", page " & $result & " to " & $choice)

proc passDays(pair: Pair; start: Date; count: int; where: string): int {.discardable.} =
  var date = start
  result = 0
  for number in 0 ..< count:
    pair.prepareDay(date, daysOfGame + number)
    result += pair.passDay(where & ", " & $date)
    date = date.dayAfter

func hasLeft(player: player.Player): bool =
  ## Is the tempted player somewhere else now?
  let game = player.computer.memory.readGame
  for id, other in game.players:
    if other.manager.isSome and game.managers[other.manager.get].player == some(id) and
        other.club == some(game.findTeam("Liverpool")): return true
  false

proc beginAgain(player: Player): Player =
  ## Another computer that goes on where the game was saved with a page open.
  let path = newFolder() / "unfinished"
  let clock = $player.computer.clock
  player.computer.saveSnapshot(player.original.program, path)
  player.close
  result = restoreFrom(path, portToCompare)
  removeFile(path) # or all of them would fill the disk
  result.wait
  result.computer.clock.continueFrom(clock)

proc playDay(player: Player; restarts: bool): tuple[player: Player, teams: int] =
  ## Play up to the next menu, and perhaps begin again at the first page about each team's job.
  result.player = player
  var last = none(JobPause)
  player.press(goOnControl)
  while result.player.controlNumbers != mainMenuControls:
    let pause = result.player.computer.memory.readJobPause
    if pause.isSome and pause != last:
      inc result.teams
      last = pause
      if restarts: result.player = result.player.beginAgain
    result.player.press(if result.player.has(doneControl): doneControl else: yesControl)

proc losesPlayer(ties: Ties; answer: int): bool =
  ## Does the tempted player go after this answer, with the bugs fixed?
  var fixed = portToCompare
  fixed.keptBugs.excl wrongApproach
  let player = restore(mainMenu, fixed)
  let memory = player.computer.memory
  memory.tempt(ties)
  memory.goTo(springDay)
  memory.write(dayCountAt, int16(daysOfGame))
  let isOver = new bool
  player.perform(proc () =
    player.computer.call(passDayAt, [])
    isOver[] = true)
  while not isOver[]:
    player.press(if doneControl in player.controlNumbers: doneControl else: answer)
  result = player.hasLeft
  player.close

proc apply(pair: Pair; name: string; answer: int) =
  ## Say, or do not say, that the person wants the job.
  let game = pair.original.computer.memory.readGame
  pair.begin(askToApplyAt, {eax: int(game.humans[person].manager), edx: int(game.findTeam(name))},
             "the question")
  if pair.press(answer, "the application").isNone: pair.press(doneControl, "the thanks")

func leads(pair: Pair; name: string): bool =
  ## Does the person lead the team?
  let game = pair.original.computer.memory.readGame
  game.isLedByHuman(game.findTeam(name))

suite "the jobs of managers":
  test "go on in a real season":
    for month in months:
      let pair = newQuietPair(seasonFolder / month)
      let date = pair.original.computer.memory.readGame.today.get
      pair.passDays(date, 5, month)
      pair.compareCareers
      pair.compareEverything(pointerScratch)

  test "are lost and found when many boards are angry":
    for month in months:
      let pair = newQuietPair(seasonFolder / month, proc (memory: OriginalMemory) =
        memory.displease(every = 5)
        memory.empty(every = 7))
      let date = pair.original.computer.memory.readGame.today.get
      check pair.passDays(date, 4, month) > 10
      pair.compareCareers
      pair.compareEverything(pointerScratch)

  test "can be asked for, taken and refused":
    for name in ["Liverpool", "Chelsea", "England"]:
      for (application, answers) in {yesControl: @[elsewhere, yesControl],
                                    yesControl: @[noControl], noControl: @[yesControl]}:
        let pair = newQuietPair(mainMenu, proc (memory: OriginalMemory) = memory.leaveVacant(name))
        pair.apply(name, application)
        for number in [daysOfGame, daysOfGame + 1, daysOfGame + 10]:
          pair.prepareDay(springDay, number)
          pair.passDay(name, answers)
        if application == yesControl: check pair.leads(name) == (yesControl in answers)
        pair.compareCareers
        pair.compareEverything(pointerScratch)

  test "can lure away a player, whom his manager may keep":
    for number, ties in allTies:
      for answers in [@[elsewhere, yesControl], @[noControl]]:
        let pair = newQuietPair(mainMenu, proc (memory: OriginalMemory) = memory.tempt(ties))
        pair.prepareDay(springDay, daysOfGame)
        check pair.passDay("contract " & $number, answers) > 0
        check pair.port.hasLeft == (number > 0 or noControl notin answers)
        pair.compareCareers
        pair.compareEverything(pointerScratch)

  test "take the answer about a player as it is meant":
    for ties in allTies:
      let canStay = ties == allTies[0] or ties.isKept
      check ties.losesPlayer(yesControl) == not canStay # yes, refuse it
      check ties.losesPlayer(noControl)

  test "are filled by the association of a country":
    let game = restore(mainMenu).computer.memory.readGame
    proc announce(keepsDirectors: bool): string =
      game.tellAppointment(game.findCountry, ManagerId(1), none(ClubId), keepsDirectors).text
    check announce(keepsDirectors = false).startsWith("The Football Association have")
    check announce(keepsDirectors = true).startsWith("The England directors have")

  test "go on after a new start with a page open":
    proc play(restarts: bool): tuple[player: Player, teams: int] =
      let player = restore(mainMenu, portToCompare)
      let memory = player.computer.memory
      memory.leaveVacant("Liverpool")
      memory.displease(every = 3)
      let team = memory.readGame.findTeam("Liverpool")
      var club = memory.readClub(team)
      club.whim = memory.readDayCount + 1
      memory.writeClub(team, club)
      memory.noteAnswer(person, team, applied)
      player.playDay(restarts)
    let (one, count) = play(restarts = false)
    let (other, sameCount) = play(restarts = true)
    check count > 3
    check sameCount == count
    let game = one.computer.memory.readGame
    check game.isLedByHuman(game.findTeam("Liverpool"))
    check firstDifference(one, other) == ""

  test "are judged at the end of a month, after some time":
    for months in [1, 2, 119, 120]:
      let pair = newQuietPair(mainMenu, proc (memory: OriginalMemory) =
        memory.leaveVacant("England")
        memory.leadCountry
        for id in [arsenal, memory.readGame.findCountry]:
          var team = memory.readClub(id)
          team.monthsInCharge = months
          memory.writeClub(id, team))
      check pair.passDays(lastOfMonth, 2, "February") == (if months < 2: 0 else: 2)
      pair.compareEverything(pointerScratch)
