## Let the days go by, step after step.
##
## A step that others do can take long, with pages that wait for the player. So nobody waits for it
## here: whoever has done one says so with `goOn`, and that begins the next one. A game that was
## closed in the middle of a step goes on in it.

import ../sim/[football_year, games]
export football_year, games

type
  YearOffice* = ref object of RootObj
    ## Those who do what a day brings.
  Opening* = object
    ## What the program was told when it was started.
    isAutomatic*: bool ## nobody plays
    keepsOutput*: bool ## Is what it prints kept in a file?

const theEnd = "The year is now 2026. Championship Manager 97-98 has been running for around " &
  "30 seasons. To continue playing, please re-load and start a new game."

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to do this")

method prepare*(office: YearOffice; opening: Opening) {.base, gcsafe.} =
  ## Get the computer ready: the mouse, the notes and the random numbers.
  fail()

method openGame*(office: YearOffice; opening: Opening) {.base, gcsafe.} =
  ## Begin with the first menu. When there is a game, `goOnAfterStart` is called.
  fail()

method begin*(office: YearOffice; step: DayStep) {.base, gcsafe.} =
  ## Begin a step. When it is done, `goOn` is called.
  fail()

method readDay*(office: YearOffice): YearDay {.base, gcsafe.} =
  ## The day as it is now.
  fail()

method keepPlan*(office: YearOffice; plan: DayPlan) {.base, gcsafe.} =
  ## Remember what the morning has found out.
  fail()

method lookAhead*(office: YearOffice; today: Date): Outlook {.base, gcsafe.} =
  ## See what the calendar has for today and later.
  fail()

method hasPersonalMatch*(office: YearOffice; date: Date): bool {.base, gcsafe.} =
  ## Does a team play that a person leads?
  fail()

method hasEverybodyNamedSquads*(office: YearOffice): bool {.base, gcsafe.} =
  ## The answer of the step before: do all persons have the squads that they need by now?
  fail()

method leave*(office: YearOffice; title, text: string) {.base, gcsafe.} =
  ## Tell the player why the program ends, and end it.
  fail()

method turnPage*(office: YearOffice; today: Date) {.base, gcsafe.} =
  ## The next day begins. Forget the transfers that are a year old.
  fail()

proc keepWaiting(office: YearOffice; day: YearDay; waitsForPlayer: bool) =
  ## Remember whether the main menu opens next time.
  var plan = day.plan
  plan.waitsForPlayer = waitsForPlayer
  office.keepPlan(plan)

proc doAtOnce(office: YearOffice; step: DayStep; day: YearDay): bool =
  ## Do a step that is only a matter of a moment. False if it is one that others do.
  case step
  of dayIsPlanned: office.keepPlan(day.planDay(office.lookAhead(day.today)))
  of menuCloses: # The days go by now, but the menu opens again after a match of a person.
    office.keepWaiting(day, office.hasPersonalMatch(day.today))
  of gameIsOver: office.leave("End Of Game", theEnd)
  of dayEnds: office.turnPage(day.today)
  of newSeasonBegins:
    office.keepWaiting(day, true)
    return false
  of competitionsGoOn .. newYearIsSaved, menuOpens, squadsAreChecked,
      seasonIsSaved .. awardsOfYearAreShown, seasonEnds, booksAreClosed: return false
  true

proc goOnAfter(office: YearOffice; step: DayStep) =
  ## Do what comes after a step, up to the first thing that others do.
  var step = step
  while true:
    let day = office.readDay
    step = day.following(step)
    if not office.doAtOnce(step, day): break
  office.begin(step)

proc goOn*(office: YearOffice; done: DayStep) =
  ## A step is done: go on with the next one.
  if done == squadsAreChecked and not office.hasEverybodyNamedSquads:
    office.goOnAfter(clubsLookForPlayers) # the player has to go back to the menu
  else: office.goOnAfter(done)

proc open*(office: YearOffice; opening: Opening) =
  ## Start the program.
  office.prepare(opening)
  office.openGame(opening)

proc goOnAfterStart*(office: YearOffice; isSavedGame: bool) =
  ## There is a game now. A saved one goes on with the main menu, as its morning is over.
  if not isSavedGame:
    office.goOnAfter(dayEnds)
    return
  office.keepWaiting(office.readDay, true)
  office.goOnAfter(clubsLookForPlayers)
