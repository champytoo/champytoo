## The course of the days in a world, against that in the hosted game.

import std/[options, os]
import states, suites, world_days
import host/[original_year_office, page_display]
import mode/football_year
import offices/[own_people, own_year_office]

const day = Date(year: 1998, month: 2, day: 28)

proc compareDays(path: string; daysOfMonth: seq[int]) =
  ## Compare what both offices know of some days, and how they go on to the next one.
  let days = newWorldDays(path)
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
    days.compareStep("after " & $today, proc () = hosted.turnPage(today),
                     proc () = own.turnPage(today))
  days.close

suite "the days of a world":
  test "are those of the hosted game when nobody plays":
    compareDays(seasonFolder / "1998-02", @[9, 28])
    compareDays(seasonFolder / "1998-05", @[30, 31])
    compareDays(seasonFolder / "1998-06", @[2, 29, 30])

  test "are those of the hosted game when a person plays":
    compareDays(mainMenu.makePath, @[16, 17, 25, 31])

  test "stop at what nobody does yet without the original":
    let days = newWorldDays(seasonFolder / "1998-02")
    days.goTo(day.day)
    let office = newPeople(days.world, days.display).newYearOffice
    office.goOnAfterStart(isSavedGame = true)
    let step = office.nextStep.get
    expect UnfinishedStep: office.playStep
    check office.nextStep == some(step)
    days.close
