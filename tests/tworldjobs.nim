## The jobs of managers in a world, against those of the original.

import std/[options, os, strutils]
import candidates, countries, other_seasons, pairs, quiet_display, states, suites, vacancies,
    world_days
import host/[computer, live_game, live_jobs, manager_careers, processor]
import play/doors
import play/days/everybody
import play/managers/[jobs, vacancies]
import play/teams/[opened_pages, team_pages]
import original_saves/[addresses, original_memory]
import sim/[games, teams]
import sim/managers/career_notes
import ui/[board_news, game_fonts]
from ui/bars import doneTarget
from player import close, computer, doneControl, gameFolder, has, perform
from walks import arsenal, chelsea

const
  passDay = 0x508E8'u32
  askToApply = 0x51C2C'u32
  hasLeftAt = 0x51678'u32
  (beginsChoice, luckAt) = (0x50E6B'u32, 0x14'u32)
    ## The original begins to choose a manager with the luck that is left on the stack from
    ## something else, until somebody can be asked. The port begins without any.
  seasonsBegunAt = 0xA44978'u32.listed
  dayCountAt = 0xA3AF7A'u32.listed
  springDay = Date(year: 1998, month: 2, day: 10)
  lastOfMonth = Date(year: 1998, month: 2, day: 28)
  person = HumanId(0)
  slips = {directorsOfCountry, wrongApproach, overflowingTrust, overflowingDemands,
           reluctantManagers}
  (noControl, yesControl, squadControl) = (0, 1, 2)

type Jobs = object
  ## Both at the same day.
  days: WorldDays
  people: People
  doors: Doors

proc newJobs(path: string; prepare: proc (memory: OriginalMemory) = nil): Jobs =
  let days = newWorldDays(path, prepare)
  days.hosted.onReaching(beginsChoice, proc (computer: Computer) =
    computer.memory.write(computer.processor[esp] + luckAt, 0'u16))
  let doors = days.newPhotoDoors
  let teamPages = days.world.newTeamPages(days.display, doors)
  teamPages.kept = pageBugs
  doors.openSquad = proc (team: ClubId) = teamPages.showTeam(team)
  days.openBy(doors)
  Jobs(days: days, people: newPeople(days.world, days.display, slips), doors: doors)

proc change(jobs: Jobs; date: Date; count: int; prepare: proc (memory: OriginalMemory) = nil) =
  ## Go to a day, which is counted from the start of the game, and change something.
  jobs.days.vary(proc (memory: OriginalMemory) =
    memory.setToday(date)
    memory.write(dayCountAt, int16(count))
    if prepare != nil: memory.prepare)

proc compareDay(jobs: Jobs; where: string): int {.discardable.} =
  ## Let all boards decide. Returns how many pages there were.
  jobs.days.compareStep(where, passDay, proc () = jobs.people.letBoardsDecide)

proc compareAnswers(jobs: Jobs; where: string; hosted, own: proc () {.gcsafe.};
                    answers: seq[int]) =
  ## Answer the first questions like this, if there are any, and the others with yes.
  var asked = 0
  jobs.days.walkStep(where, hosted, own, proc (pages: Pair) =
    while pages.original.answer[].isNone:
      if pages.original.has(yesControl) and not pages.original.has(doneControl):
        pages.press(if asked < answers.len: answers[asked] else: yesControl, where)
        inc asked
      else: pages.press(doneControl, where))
  jobs.days.compareWorlds(where)

proc decide(jobs: Jobs; where: string; answers: seq[int]) =
  ## Let all boards decide, and answer.
  let computer = jobs.days.hosted
  jobs.compareAnswers(where, proc () = discard computer.call(passDay, []),
                      proc () = jobs.people.letBoardsDecide, answers)

proc apply(jobs: Jobs; name: string; answer: int) =
  ## Say, or do not say, that the person wants the job at a team.
  let game {.cursor.} = jobs.days.world.game
  let (id, team) = (game.humans[person].manager, game.findTeam(name))
  let computer = jobs.days.hosted
  jobs.compareAnswers("the application", proc () =
    discard computer.call(askToApply, {eax: int(id), edx: int(team)}),
    proc () = jobs.people.letPersonApply(id, team), @[answer])

proc leads(jobs: Jobs; name: string): bool =
  ## Does the person lead the team?
  let game {.cursor.} = jobs.days.world.game
  game.isLedByHuman(game.findTeam(name))

proc askAboutPast(computer: Computer): seq[tuple[expected, found: bool]] =
  ## Has a dismissed manager left two teams lately, for the original and for the port? However known
  ## he is, and however many seasons later.
  let memory = computer.memory
  let id = memory.readClub(arsenal).manager.get
  computer.noteEnd(arsenal, hasResigned = false)
  let now = memory.readGame.seasonsBegun
  result = @[]
  for reputation in countup(0, 200, 25):
    var manager = memory.readManager(id)
    manager.reputation = reputation
    memory.writeManager(id, manager)
    for season in now .. now + 32:
      memory.write(seasonsBegunAt, uint8(season))
      for team in [arsenal, chelsea]:
        let hasLeft = computer.call(hasLeftAt, {eax: int(team), edx: int(id)}) and 0xFF
        result.add (hasLeft != 0, computer.readCareer(id).hasLeftLately(team, reputation, season))

type SureDisplay = ref object of QuietDisplay
  answer: bool ## to every question
  whileAsked: proc () {.gcsafe.}

method ask(display: SureDisplay; ignored: Option[int]): int =
  if doneTarget in display.targets: return doneTarget
  if display.whileAsked != nil: display.whileAsked()
  ord(display.answer)

proc readDay(prepare: proc (memory: OriginalMemory)): World =
  ## A world on which boards decide today.
  let start = restoreFrom(mainMenu.makePath)
  let memory = start.computer.memory
  memory.prepare
  memory.setToday(springDay)
  memory.write(dayCountAt, int16(daysOfGame))
  result = start.readWorld
  start.close

proc newSureDisplay(answer: bool): SureDisplay =
  SureDisplay(lettering: readGameFonts().measure, answer: answer)

proc findClubOnOffer(): tuple[found, expected: Option[ClubId]] =
  ## The club of a person who is asked to lead Liverpool, and has not said anything yet.
  let world = readDay(proc (memory: OriginalMemory) =
    memory.leaveVacant("Liverpool")
    memory.noteAnswer(person, memory.readGame.findTeam("Liverpool"), applied))
  let (display, found) = (newSureDisplay(false), new Option[ClubId])
  display.whileAsked = proc () =
    found[] = world.game.managers[world.game.humans[person].manager].club
  world.newPeople(display).letBoardsDecide
  (found[], some(world.game.findTeam("Liverpool")))

proc losesPlayer(ties: Ties; isRefused: bool): bool =
  ## Does the tempted player go after this answer, without the original's mistake?
  let world = readDay(proc (memory: OriginalMemory) = memory.tempt(ties))
  world.newPeople(newSureDisplay(isRefused)).letBoardsDecide
  let team = world.game.findTeam("Liverpool")
  let manager = world.game.clubs[team].manager
  if manager.isNone: return false
  let player = world.game.managers[manager.get].player
  player.isSome and world.game.players[player.get].club == some(team)

proc askAboutPast(state: string): seq[tuple[expected, found: bool]] =
  let player = restoreFrom(state, originalOnly)
  let answers = new typeof(result)
  player.perform(proc () = answers[] = player.computer.askAboutPast)
  player.close
  answers[]

suite "the jobs of a world":
  test "are those of the original when many boards are angry":
    var pages = 0
    for (path, date) in {
        seasonFolder / "1997-11": Date(year: 1997, month: 11, day: 20),
        stateFolder / "seasons" / "france-italy-spain" / "1998-05":
          Date(year: 1998, month: 5, day: 2),
        seasonFolder / "1998-06": Date(year: 1998, month: 6, day: 30)}:
      let jobs = newJobs(path, proc (memory: OriginalMemory) =
        memory.displease(every = 5)
        memory.empty(every = 7))
      for day in [daysOfGame, daysOfGame + 1]:
        jobs.change(date, day)
        pages += jobs.compareDay($date & ", day " & $day)
      jobs.days.close
    check pages > 20

  test "go to managers of all kinds, as in the original":
    const seasons = [0, 5, 13, 24]
    let jobs = newJobs(seasonFolder / "1998-02")
    for turn, passed in seasons:
      let teams = jobs.days.world.game.listTeams(turn)
      let day = daysOfGame + turn
      for i, team in teams:
        jobs.days.hosted.dismiss(team, day, isForgotten = i mod 3 != 0)
      jobs.change(springDay, day, proc (memory: OriginalMemory) =
        memory.varyBoards(passed)
        memory.mixManagers(turn, teams[^1]))
      check jobs.compareDay("turn " & $turn) > 5
    jobs.days.close

  test "can be asked for, taken and refused":
    let jobs = newJobs(mainMenu.makePath)
    var day = daysOfGame
    for (name, application, answers) in [
        ("Everton", noControl, @[noControl]), ("Chelsea", yesControl, @[noControl]),
        ("England", yesControl, @[yesControl]),
        ("Liverpool", yesControl, @[squadControl, yesControl])]:
      jobs.change(springDay, day, proc (memory: OriginalMemory) = memory.leaveVacant(name))
      jobs.apply(name, application)
      jobs.decide(name, answers)
      check jobs.leads(name) == (yesControl in answers)
      day += 10 # when the board of the next one asks somebody
    jobs.days.close

  test "let the person look at the players first as if they were theirs":
    let (found, expected) = findClubOnOffer()
    check found == expected

  test "can lure away a player, whom his manager may keep":
    for answers in [@[noControl], @[yesControl]]:
      let jobs = newJobs(mainMenu.makePath)
      for number, ties in allTies:
        jobs.change(springDay, daysOfGame, proc (memory: OriginalMemory) = memory.tempt(ties))
        jobs.decide("contract " & $number, if number > 0: @[] else: answers)
      jobs.days.close

  test "take the answer about a player as it is meant":
    for ties in allTies:
      let canStay = ties == allTies[0] or ties.isKept
      check ties.losesPlayer(isRefused = true) == not canStay
      check ties.losesPlayer(isRefused = false)

  test "are filled by the association of a country":
    let start = restore(mainMenu)
    let game = start.computer.memory.readGame
    start.close
    proc announce(keepsDirectors: bool): string =
      game.tellAppointment(game.findCountry, ManagerId(1), none(ClubId), keepsDirectors).text
    check announce(keepsDirectors = false).startsWith("The Football Association have")
    check announce(keepsDirectors = true).startsWith("The England directors have")

  test "are not for somebody who had to go there lately":
    let answers = askAboutPast(seasonFolder / "1998-02")
    for (expected, found) in answers: check found == expected
    let hasFound = (true, true) in answers
    check hasFound

  test "are judged at the end of a month, after some time":
    let jobs = newJobs(mainMenu.makePath, leadCountry)
    for months in [1, 2, 119, 120]:
      jobs.change(lastOfMonth, daysOfGame, proc (memory: OriginalMemory) =
        for id in [arsenal, memory.readGame.findCountry]:
          var team = memory.readClub(id)
          team.monthsInCharge = months
          memory.writeClub(id, team))
      let isTold = jobs.compareDay($months & " months") > 0
      check isTold == (months > 1)
    jobs.days.close
