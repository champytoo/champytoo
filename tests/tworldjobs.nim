## The jobs of managers in a world, against those of the original.

import std/[options, os]
import countries, states, suites, vacancies, world_days
import host/[live_game, live_jobs, manager_careers, processor]
import offices/[own_jobs, own_people]
import original_saves/[addresses, original_memory]
import sim/[career_notes, games]

const
  passDay = 0x508E8'u32
  askToApply = 0x51C2C'u32
  dayCountAt = 0xA3AF7A'u32.listed
  springDay = Date(year: 1998, month: 2, day: 10)
  lastOfMonth = Date(year: 1998, month: 2, day: 28)
  person = HumanId(0)

proc prepareDay(memory: OriginalMemory; date: Date; count: int) =
  memory.goTo(date)
  memory.write(dayCountAt, int16(count))

proc compareJobs(path: string; date: Date; days: seq[int];
                 prepare: proc (memory: OriginalMemory); seed = none(int)): int {.discardable.} =
  ## Let all boards decide on some days, which are counted from the start of the game. Returns how
  ## many pages there were, if there is no seed for the answers.
  let both = newWorldDays(path, prepare)
  let people = newPeople(both.world, both.display,
                         {directorsOfCountry, wrongApproach, overflowingTrust})
  result = 0
  for number in 0 ..< days.len:
    let day = days[number]
    both.vary(proc (memory: OriginalMemory) = memory.prepareDay(date, day))
    result += both.compareStep("day " & $day, passDay, proc () = people.letBoardsDecide,
                               seed = seed)
  both.close

proc compareApplication(answer: int) =
  ## Say, or do not say, that the person wants the job at Liverpool.
  let both = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    memory.leaveVacant("Liverpool"))
  let people = newPeople(both.world, both.display)
  let game {.cursor.} = both.world.game
  let (id, team) = (game.humans[person].manager, game.findTeam("Liverpool"))
  both.compareStep("answer " & $answer, askToApply, proc () = people.letPersonApply(id, team),
                   @[(eax, int(id)), (edx, int(team))], some(answer))
  both.close

proc compareGrudge() =
  ## Let Liverpool look for a manager. The best one had to go there a moment ago.
  let both = newWorldDays(mainMenu.makePath)
  let people = newPeople(both.world, both.display)
  let team = both.world.game.findTeam("Liverpool")
  let best = both.world.game.clubs[team].manager.get
  both.hosted.noteEnd(team, dismissed)
  both.vary(proc (memory: OriginalMemory) =
    memory.leaveVacant("Liverpool")
    var manager = memory.readManager(best)
    manager.reputation = 150
    memory.writeManager(best, manager)
    memory.prepareDay(springDay, daysOfGame))
  both.compareStep("a new manager", passDay, proc () = people.letBoardsDecide)
  check both.world.game.clubs[team].manager.get != best
  both.close

suite "the jobs of a world":
  test "are those of the original when many boards are angry":
    for (month, date) in {"1997-11": Date(year: 1997, month: 11, day: 20),
                          "1998-06": Date(year: 1998, month: 6, day: 30)}:
      check compareJobs(seasonFolder / month, date, @[daysOfGame, daysOfGame + 1],
                        proc (memory: OriginalMemory) =
        memory.displease(every = 5)
        memory.empty(every = 7)) > 10

  test "are those of the original when a person wants one":
    for name in ["Liverpool", "England"]:
      let days = @[daysOfGame, daysOfGame + 1, daysOfGame + 10]
      check compareJobs(mainMenu.makePath, springDay, days, proc (memory: OriginalMemory) =
        memory.leaveVacant(name)
        memory.noteAnswer(person, memory.readGame.findTeam(name), applied)) > 0
    for seed in 0 .. 3: # so that they refuse it in the end, too
      compareJobs(mainMenu.makePath, springDay, @[daysOfGame], proc (memory: OriginalMemory) =
        memory.leaveVacant("Liverpool")
        memory.noteAnswer(person, memory.readGame.findTeam("Liverpool"), applied), some(seed))

  test "are those of the original when one is for a player of a person":
    for ties in allTies:
      check compareJobs(mainMenu.makePath, springDay, @[daysOfGame],
                        proc (memory: OriginalMemory) = memory.tempt(ties)) > 0
    for seed in 0 .. 3: # so that he is refused too
      compareJobs(mainMenu.makePath, springDay, @[daysOfGame],
                  proc (memory: OriginalMemory) = memory.tempt(allTies[0]), some(seed))

  test "are those of the original when a person applies":
    for answer in 0 .. 3: compareApplication(answer)

  test "are not for somebody who had to go there lately":
    compareGrudge()

  test "are judged at the end of a month":
    check compareJobs(mainMenu.makePath, lastOfMonth, @[daysOfGame], proc (memory: OriginalMemory) =
      memory.leaveVacant("England")
      memory.leadCountry) > 0
