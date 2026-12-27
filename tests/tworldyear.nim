## The course of the days in a world, against that in the hosted game.

import std/[options, os]
import states, suites, world_days
import host/[guest_memory, live_calendar, live_fixtures, original_year_office, page_display,
             processor]
from walks import appoint, brentford, chelsea
import mode/football_year
import offices/[own_people, own_year_office]

const
  tellNextMatches = 0x43874'u32
  showResults = 0x44414'u32
  goShopping = 0x7BB28'u32
  firstMatches = Date(year: 1997, month: 8, day: 9)
  day = Date(year: 1998, month: 2, day: 28)

func registers(date: Date): seq[(Register, int)] =
  ## Where the original expects a date.
  @[(eax, date.day), (edx, date.month), (ebx, date.year - firstYear)]

proc compareDays(path: string; daysOfMonth: seq[int]; prepare: proc (memory: GuestMemory) = nil) =
  ## Compare what both offices know of some days, and how they go on to the next one.
  let days = newWorldDays(path, prepare)
  let hosted = days.hosted.newYearOffice(days.hosted.newHostDisplay)
  let own = newPeople(days.world, days.display).newYearOffice
  for day in daysOfMonth:
    days.goTo(day)
    let today = days.world.game.today.get
    var (expected, found) = (hosted.readDay, own.readDay)
    expected.plan = found.plan # that is on the stack of the original
    check found == expected
    check own.hasPersonalMatch(today) == hosted.hasPersonalMatch(today)
    let expectedOutlook = new Outlook
    let foundOutlook = new Outlook
    days.compareStep("the outlook of " & $today,
                     proc () = expectedOutlook[] = hosted.lookAhead(today),
                     proc () = foundOutlook[] = own.lookAhead(today))
    check foundOutlook[] == expectedOutlook[]
    days.compareStep("the next matches on " & $today, tellNextMatches,
                     proc () = own.perform(nextMatchesAreTold))
    days.compareStep("the results of " & $today, showResults,
                     proc () = own.perform(matchesAreMoved), today.registers)
    days.compareStep("after " & $today, proc () = hosted.turnPage(today),
                     proc () = own.turnPage(today))
  days.close

proc compareQuietDays(path: string; daysOfMonth: seq[int]) =
  ## Compare the steps about matches on days that have none.
  let days = newWorldDays(path)
  let own = newPeople(days.world, days.display).newYearOffice
  for day in daysOfMonth:
    days.goTo(day)
    let today = days.world.game.today.get
    check days.world.calendar.fixturesOn(today).len == 0
    for (step, listing, registers) in [(matchesAreMoved, showResults, today.registers),
                                       (matchesArePlayed, 0x53290'u32, @[]),
                                       (tablesAreOrdered, 0x6A028'u32, @[]),
                                       (moreMatchesAreMoved, showResults, today.registers)]:
      let step = step
      days.compareStep($step & " on " & $today, listing, proc () = own.perform(step), registers)
  days.close

proc appointTwo(memory: GuestMemory) =
  memory.appoint(chelsea, 0)
  memory.appoint(brentford, 1)

proc compareShopping(path: string; daysOfMonth: seq[int]) =
  ## Compare the days on which managers hear of the deadlines, and what clubs do then.
  const seed = 11
  let days = newWorldDays(path, appointTwo)
  let own = newPeople(days.world, days.display,
                      {low(YearMistake) .. high(YearMistake)}).newYearOffice
  for day in daysOfMonth:
    days.goTo(day)
    days.compareStep("the shopping of day " & $day, goShopping,
                     proc () = own.perform(clubsLookForPlayers), seed = some(seed + day))
  days.close

proc announceNothing(memory: GuestMemory) =
  ## Let nobody know yet when the season begins.
  for match in memory.readFixtures(firstMatches):
    var unknown = match
    unknown.isAnnounced = false
    memory.changeFixture(unknown)

suite "the days of a world":
  test "are those of the hosted game when nobody plays":
    compareDays(seasonFolder / "1998-02", @[9, 28])
    compareDays(seasonFolder / "1998-05", @[30, 31])
    compareDays(seasonFolder / "1998-06", @[2, 29, 30])

  test "are those of the hosted game when a person plays":
    compareDays(mainMenu.makePath, @[16, 17, 25, 31])

  test "need nothing about matches when there are none":
    compareQuietDays(mainMenu.makePath, @[16, 17, 25])
    compareQuietDays(seasonFolder / "1998-02", @[5, 27])

  test "are those of the hosted game when somebody waits for a match":
    compareDays(seasonFolder / "1997-11", @[1, 8, 9, 19], appointTwo)
    compareDays(mainMenu.makePath, @[16], announceNothing)

  test "tell of the deadlines for transfers as the hosted game does":
    compareShopping(seasonFolder / "1998-03", @[13, 27, 28])

  test "leave to others what belongs to the pages of the game":
    let days = newWorldDays(seasonFolder / "1998-02")
    days.goTo(day.day)
    let office = newPeople(days.world, days.display).newYearOffice
    office.goOnAfterStart(isSavedGame = true)
    let step = office.nextStep.get
    expect UnfinishedStep: office.playStep
    check office.nextStep == some(step)
    days.close
