## The national squads of a world, against those of the original: whom the computer calls up, what
## people are told about their own squads, and the page on which they call somebody up.

import std/[options, os]
import countries, known_runs, pairs, quiet_display, states, suites, world_days
import host/[computer, hosted_world, live_game, processor]
import offices/[own_associations, own_call_up, own_people]
import sim/[call_ups, gatherings, national_squads, squads, teams]
import ui/[game_fonts, national_squads]
import world/bookkeeping
from player import computer, controlNumbers, doneControl

const
  visitCountries = 0x4C400'u32 ## each day; with 1 in `eax`, only to see if somebody forgot it
  onlyChecks = 1
  callUpPage = 0x4D038'u32
  buttonsOfPage = 3
  beforeSeason = Date(year: 1997, month: 7, day: 16)
  beforeQualifiers = Date(year: 1997, month: 8, day: 10)
  dayAfterNaming = Date(year: 1997, month: 8, day: 12)
  playersToCallUp = 6

type Occasion = tuple[date: Date, squadSize, missing: int]

const occasions: seq[Occasion] = @[
  (beforeSeason, 0, 0), (beforeQualifiers, 0, 0), (beforeQualifiers, 9, 2),
  (beforeQualifiers, 18, 0), (beforeQualifiers, 25, 0), (beforeQualifiers, 26, 0),
  (dayAfterNaming, 27, 1), (dayAfterNaming, 22, 4), (dayAfterNaming, 20, 0)]

proc shareSquads(days: WorldDays) =
  ## Let the hosted game have the national teams of the world, and what players are called up for.
  let memory = days.hosted.memory
  for id in days.world.game.clubs.ids:
    if days.world.game.isNational(id): memory.writeClub(id, days.world.game.clubs[id])
  for id, player in days.world.game.players:
    if memory.readPlayer(id).callUp != player.callUp or player.daysInjured > 0:
      memory.writePlayer(id, player)

proc visit(days: WorldDays; people: OwnPeople; where: string) =
  ## See if somebody forgot a squad, and then let all countries name theirs.
  var hosted, own: bool
  days.compareStep(where & ", checks",
    hosted = proc () =
      hosted = (days.hosted.call(visitCountries, {eax: onlyChecks}) and 0xFF) != 0,
    own = proc () = own = people.haveAllNamedSquads)
  note($own)
  check isAlone() or hosted == own
  days.compareStep(where & ", squads", visitCountries, proc () = people.letCountriesNameSquads)

proc compareSquads(path: string; starts: openArray[Date]; areManyInjured = false) =
  ## Let some days from each date on bring nothing but national squads, from which some withdraw.
  const daysToSee = 3
  let days = newWorldDays(path)
  let people = newPeople(days.world, days.display, {wrongDayForUnder21})
  if areManyInjured:
    days.world.game.injureMany
    days.shareSquads
  for start in starts:
    var date = start
    for _ in 1 .. daysToSee:
      days.goTo(date)
      days.visit(people, $date)
      days.world.game.withdrawSome
      days.shareSquads
      date = date.dayAfter
  days.close

proc choose(pages: Pair; action: int; where: string) =
  ## Do something on the page of a player, if it is offered. The last button answers every question
  ## with yes.
  if action notin pages.port.controlNumbers: return
  pages.press(action, where)
  while pages.port.controlNumbers.len < buttonsOfPage:
    pages.press(pages.port.controlNumbers[^1], where)

proc callUp(days: WorldDays; people: OwnPeople; player: PlayerId; where: string) =
  ## Click all that the page of a player offers.
  proc clickAll(pages: Pair) =
    for action in [0, 1, 0, 2, 3, 2]: pages.choose(action, where & ", " & $action)
    check pages.press(doneControl, where).isSome
  days.walkStep(where, proc () = discard days.hosted.call(callUpPage, {eax: int(player)}),
                proc () = people.letPersonCallUp(player), clickAll)

proc compareOwnSquads() =
  ## Let a person lead England, with squads of all sizes, and call up some players on each day.
  let days = newWorldDays(mainMenu.makePath, leadCountry)
  let people = newPeople(days.world, days.display, {wrongDayForUnder21})
  let members = days.world.game.listGoodOnes
  for number, occasion in occasions:
    days.goTo(occasion.date)
    days.world.game.nameSquad(occasion.squadSize, occasion.missing)
    days.shareSquads
    days.visit(people, $occasion)
    days.world.game.nameSquad(occasion.squadSize, occasion.missing)
    days.shareSquads
    for turn in 0 ..< playersToCallUp:
      let player = members[(number * playersToCallUp + turn * 5) mod members.len]
      days.callUp(people, player, $occasion & ", player " & $int(player))
    days.compareWorlds($occasion & ", the page")
  days.close

proc countBusy(mistakes: set[YearMistake]): int =
  ## Let all countries name squads. How many players under 21 have a match of their club soon after
  ## that of their country?
  let world = restoreFrom(seasonFolder / "1997-08").computer.readWorld
  template game: untyped = world.game
  (game.today, game.weekday) = (some(beforeQualifiers), beforeQualifiers.weekday)
  newPeople(world, newQuietDisplay(readGameFonts().measure), mistakes)
    .letCountriesNameSquads
  result = 0
  for team, squad in game.clubs:
    if not squad.isUnder21: continue
    let match = game.findUnder21Match(team, world.fixturesOn)
    for id in squad.squadPlayers:
      template player: untyped = game.players[id]
      if player.callUp == inUnder21Team and player.club.isSome and
          game.findClubMatch(player.club.get, match.date, world.fixturesOn).isSoon: inc result

suite "the national squads of a world":
  comparedTest "are those of the original when nobody plays":
    compareSquads(seasonFolder / "1997-10", [Date(year: 1997, month: 10, day: 1),
                                            Date(year: 1997, month: 11, day: 5)])
  comparedTest "are those of the original for the matches of a tournament":
    compareSquads(seasonFolder / "1998-05", [Date(year: 1998, month: 5, day: 31)],
                  areManyInjured = true)
  comparedTest "are those of the original when a person leads a club":
    compareSquads(mainMenu.makePath, [beforeQualifiers])
  comparedTest "are those that a person who leads a country names":
    compareOwnSquads()
  test "can be larger while there is no match, but not for one":
    let club = Club(squadSize: mostNamed)
    check club.answerCallUp(noMatches) == canCallUp
    check club.answerCallUp(nameSquad) == squadIsFull
    check Game().describe(Gathering(task: noMatches), ClubId(1)) == "squad"
  test "leave the young players to clubs that need them":
    check countBusy({}) == 0
    check countBusy({wrongDayForUnder21}) > 0
