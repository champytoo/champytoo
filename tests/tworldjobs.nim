## The jobs of managers in a world, against those of the hosted game.

import std/[os]
import countries, states, suites, vacancies, world_days
import host/[guest_memory, layout, live_game, live_jobs]
import offices/[own_jobs, own_people]
import sim/games

const
  passDay = 0x508E8'u32
  dayCountAt = 0xA3AF7A'u32.listed
  springDay = Date(year: 1998, month: 2, day: 10)
  lastOfMonth = Date(year: 1998, month: 2, day: 28)
  person = HumanId(0)

proc prepareDay(memory: GuestMemory; date: Date; count: int) =
  memory.goTo(date)
  memory.write(dayCountAt, int16(count))

proc compareJobs(path: string; date: Date; days: seq[int];
                 prepare: proc (memory: GuestMemory)): int {.discardable.} =
  ## Let all boards decide on some days, which are counted from the start of the game. Returns how
  ## many pages there were.
  let both = newWorldDays(path, prepare)
  let people = newPeople(both.world, both.display, {directorsOfCountry, wrongApproach})
  for number in 0 ..< days.len:
    let day = days[number]
    both.vary(proc (memory: GuestMemory) = memory.prepareDay(date, day))
    result += both.compareStep("day " & $day, passDay, proc () = people.letBoardsDecide)
  both.close

suite "the jobs of a world":
  test "are those of the hosted game when many boards are angry":
    for (month, date) in {"1997-11": Date(year: 1997, month: 11, day: 20),
                          "1998-06": Date(year: 1998, month: 6, day: 30)}:
      check compareJobs(seasonFolder / month, date, @[daysOfGame, daysOfGame + 1],
                        proc (memory: GuestMemory) =
        memory.displease(every = 5)
        memory.empty(every = 7)) > 10

  test "are those of the hosted game when a person wants one":
    for name in ["Liverpool", "England"]:
      let days = @[daysOfGame, daysOfGame + 1, daysOfGame + 10]
      check compareJobs(mainMenu.makePath, springDay, days, proc (memory: GuestMemory) =
        memory.leaveVacant(name)
        memory.noteAnswer(person, memory.readGame.findTeam(name), applied)) > 0

  test "are those of the hosted game when one is for a player of a person":
    for ties in allTies:
      check compareJobs(mainMenu.makePath, springDay, @[daysOfGame],
                        proc (memory: GuestMemory) = memory.tempt(ties)) > 0

  test "are judged at the end of a month":
    check compareJobs(mainMenu.makePath, lastOfMonth, @[daysOfGame], proc (memory: GuestMemory) =
      memory.leaveVacant("England")
      memory.leadCountry) > 0
