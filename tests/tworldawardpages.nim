## Awards of all kinds in a world, given and shown, against the original.

import std/sequtils
import host/original_front_office
import offices/[doors, own_awards, own_backstage, own_people, team_pages]
import original_saves/[addresses, original_memory]
import made_up_awards, pairs, states, suites, world_days
from player import controls, doneControl

const
  allViews = 8
  nextCountry = 8
  firstManager = 10 ## of those that can be clicked
  todaysMonthAt = 0xA4496E'u32.listed
  awardMonths = [8, 12, 8, 9, 1] ## for each choice of leagues

type AwardDays = object
  days: WorldDays
  people: OwnPeople

proc newAwardDays(state: State): AwardDays =
  let days = newWorldDays(state.makePath)
  let doors = newDoors()
  let backstage = days.world.newBackstage(days.display, doors)
  doors.openManager = proc (manager: ManagerId) = backstage.showManager(manager)
  days.openBy(doors)
  AwardDays(days: days,
            people: newPeople(days.world, days.display, {foulPlayAward, rareEuropeanMatches}))

proc lookAtSeasons(awards: AwardDays; leagues: seq[Country]; views = allViews) =
  ## See the awards of each country.
  let people = awards.people
  awards.days.comparePage($leagues, annualAwardsAt, proc () = people.showAnnualAwards, @[],
                          proc (pages: Pair) =
    for country in leagues:
      for view in 0 ..< views: pages.press(view, "view " & $view & " of " & $country)
      if leagues.len > 1: pages.press(nextCountry, "the country after " & $country))

proc lookAtMadeUpSeasons(awards: AwardDays; leagues: seq[Country]; views = allViews) =
  awards.days.vary(proc (memory: OriginalMemory) =
    memory.letPlay(leagues)
    memory.fillSeasons)
  awards.lookAtSeasons(leagues, views)

proc lookAtMonths(awards: AwardDays; month: int; leagues: seq[Country]) =
  ## See the managers of each country, and the page of one of them.
  let people = awards.people
  awards.days.vary(proc (memory: OriginalMemory) =
    memory.letPlay(leagues)
    memory.write(todaysMonthAt, uint8(month))
    memory.fillMonths)
  awards.days.comparePage($leagues, monthlyAwardsAt, proc () = people.showMonthlyAwards, @[],
                          proc (pages: Pair) =
    for turn, country in leagues:
      let managers = pages.original.controls.mapIt(it.number).filterIt(
        it in firstManager ..< doneControl)
      if managers.len > 0:
        pages.press(managers[turn mod managers.len], "a manager of " & $country)
        pages.press(doneControl, "back from the manager")
      if leagues.len > 1: pages.press(nextCountry, "the country after " & $country))

proc give(awards: AwardDays; choice: int; listing: Address; month: int;
          own: proc (people: OwnPeople) {.nimcall, gcsafe.}): int =
  ## Let everybody have played a season, and return how many messages there were.
  let people = awards.people
  awards.days.vary(proc (memory: OriginalMemory) =
    memory.letPlay(leagueChoices[choice])
    memory.write(todaysMonthAt, uint8(month))
    memory.playSeason(choice))
  awards.days.compareStep("the awards of " & $leagueChoices[choice], listing,
                          proc () = people.own)

suite "made-up awards of a world":
  test "are shown as by the original in every season, and before there are any":
    let awards = newAwardDays(severalManagers)
    awards.lookAtSeasons(@[england])
    for leagues in leagueChoices: awards.lookAtMadeUpSeasons(leagues)
    awards.days.close
  test "are shown first of the country that the original chooses when nobody plays":
    let awards = newAwardDays(unattended)
    for i in 1 .. inOrder.high:
      awards.lookAtMadeUpSeasons(@[inOrder[i], inOrder[i - 1]], views = 1)
    awards.days.close
  test "are shown as by the original in every month":
    let awards = newAwardDays(severalManagers)
    for choice, leagues in leagueChoices: awards.lookAtMonths(choice + 6, leagues)
    awards.days.close
  test "of a year go to those whom the original honors":
    let awards = newAwardDays(severalManagers)
    var messages = 0
    for choice in 0 .. leagueChoices.high:
      messages += awards.give(choice, giveAnnualAwardsAt, 7, giveAnnualAwards)
    check messages > 3
    awards.days.close
  test "of a month go to those whom the original honors":
    let awards = newAwardDays(severalManagers)
    var messages = 0
    for choice, month in awardMonths:
      messages += awards.give(choice, giveMonthlyAwardsAt, month, giveMonthlyAwards)
    check messages > 2
    awards.days.close
