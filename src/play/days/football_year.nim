## Let the days go by, step after step.
##
## A step that others do can take long, with pages that wait for the player. So nobody waits for it
## here: whoever has done one says so with `goOn`, and that begins the next one. A game that was
## closed in the middle of a step goes on in it.

import ../../sim/[football_year, games]
export football_year, games

type
  FootballYear* = ref object of RootObj
    ## The days of a football year. What a step of a day brings is left to the types that
    ## derive from this: `WorldYear` in a world, and in the tests also the original's program.

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to do this")

method begin*(year: FootballYear; step: DayStep) {.base, gcsafe.} =
  ## Begin a step. When it is done, `goOn` is called.
  fail()

method readDay*(year: FootballYear): YearDay {.base, gcsafe.} =
  ## The day as it is now.
  fail()

method keepPlan*(year: FootballYear; plan: DayPlan) {.base, gcsafe.} =
  ## Remember what the morning has found out.
  fail()

method lookAhead*(year: FootballYear; today: Date): Outlook {.base, gcsafe.} =
  ## See what the calendar has for today and later.
  fail()

method hasPersonalMatch*(year: FootballYear; date: Date): bool {.base, gcsafe.} =
  ## Does a team play that a person leads?
  fail()

method hasEverybodyNamedSquads*(year: FootballYear): bool {.base, gcsafe.} =
  ## The answer of the step before: do all persons have the squads that they need by now?
  fail()

method turnPage*(year: FootballYear; today: Date) {.base, gcsafe.} =
  ## The next day begins. Forget the transfers that are a year old.
  fail()

proc keepWaiting(year: FootballYear; day: YearDay; waitsForPlayer: bool) =
  ## Remember whether the main menu opens next time.
  var plan = day.plan
  plan.waitsForPlayer = waitsForPlayer
  year.keepPlan(plan)

proc doAtOnce(year: FootballYear; step: DayStep; day: YearDay): bool =
  ## Do a step that is only a matter of a moment. False if it is one that others do.
  case step
  of dayIsPlanned: year.keepPlan(day.planDay(year.lookAhead(day.today)))
  of menuCloses: # The days go by now, but the menu opens again after a match of a person.
    year.keepWaiting(day, year.hasPersonalMatch(day.today))
  of dayEnds: year.turnPage(day.today)
  of newSeasonBegins:
    year.keepWaiting(day, true)
    return false
  of competitionsGoOn .. newYearIsSaved, menuOpens, squadsAreChecked,
      seasonIsSaved .. awardsOfYearAreShown, seasonEnds, booksAreClosed: return false
  true

proc goOnAfter(year: FootballYear; step: DayStep) =
  ## Do what comes after a step, up to the first thing that others do.
  var step = step
  while true:
    let day = year.readDay
    step = day.following(step)
    if not year.doAtOnce(step, day): break
  year.begin(step)

proc goOn*(year: FootballYear; done: DayStep) =
  ## A step is done: go on with the next one.
  if done == squadsAreChecked and not year.hasEverybodyNamedSquads:
    year.goOnAfter(clubsLookForPlayers) # the player has to go back to the menu
  else: year.goOnAfter(done)

proc goOnAfterStart*(year: FootballYear; isSavedGame: bool) =
  ## There is a game now. A saved one goes on with the main menu, as its morning is over.
  if not isSavedGame:
    year.goOnAfter(dayEnds)
    return
  year.keepWaiting(year.readDay, true)
  year.goOnAfter(clubsLookForPlayers)
