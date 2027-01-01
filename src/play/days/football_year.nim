## The football year of a world: the days go by, and each step of a day is done.

import std/[options, strutils]
import ../../sim/[calendar, football_year, games, teams]
import ../../ui/[display, languages, notices, wording]
import ../../world/[bookkeeping, record_books]
import ../[doors, everybody]
import ../competitions/[competitions_today, league_days, match_results, organizer]
import ../countries/associations
import ../managers/job_days
import ../matches/[match_day, match_host]
import ../teams/team_pages
import ../transfers/market_days
import awards, club_days, player_days, season_end

export games
export football_year

# --- One step after the other ---
# A step that others do can take long, with pages that wait for the player. So nobody waits for it
# here: whoever has done one says so with `goOn`, and that begins the next one. A game that was
# closed in the middle of a step goes on in it.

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

method goesOnByDay*(year: FootballYear): bool {.base, gcsafe.} = false
  ## Does the player only want to go on to the next day? The original does not ask.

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
    year.keepWaiting(day, year.hasPersonalMatch(day.today) or year.goesOnByDay)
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

# --- The steps in a world ---
# A step begins when somebody calls `playStep`, and it is over when that returns. So one can stop
# between two steps, and the days do not pile up as calls within calls.

type
  UnfinishedStep* = object of CatchableError
    ## It belongs to whoever runs the days: the menu, saving, and what `goOn` does by itself. The
    ## text is its name in words.
  WorldYear* = ref object of FootballYear
    people: People
    doors: Doors
    organizer: Organizer
    matchDay: MatchDay
    next: Option[DayStep] ## the one that has begun, if there is a game
    isDayByDay*: bool ## as the player has asked for on the main menu
    hasSquads: bool ## Do all persons have the squads that they need, as far as was checked?

const menuKeys = {'M', backCharacter} ## The original only has the first one.

template world(year: WorldYear): World = year.people.world

proc newWorldYear*(people: People; doors: Doors; host: MatchHost;
                   letsBannedHolderPlay = false): WorldYear =
  ## The `host` holds the matches.
  let (world, display) = (people.world, people.display)
  let organizer = world.newOrganizer(display, doors, people.kept)
  organizer.letsBannedHolderPlay = letsBannedHolderPlay
  doors.connectPrizes(organizer)
  WorldYear(people: people, doors: doors, organizer: organizer,
            matchDay: world.newMatchDay(display, host, organizer))

proc newWorldYear*(people: People; doors = newDoors()): WorldYear =
  ## The same with matches that nobody has comments for.
  people.newWorldYear(doors, people.world.newTeamPages(people.display, doors).newMatchHost)

func nextStep*(year: WorldYear): Option[DayStep] = year.next

method begin(year: WorldYear; step: DayStep) = year.next = some(step)

proc resume*(year: WorldYear; step: DayStep) =
  ## Go on in a game that was left before this step.
  let people = year.people
  people.onNewMarket: discard
  year.next = some(step)

func describe(step: DayStep): string =
  ## Its name in words, such as `matches are played`.
  result = ""
  for letter in $step:
    if letter in 'A' .. 'Z': result.add ' '
    result.add letter.toLowerAscii

proc miss(step: DayStep) {.noreturn.} =
  raise newException(UnfinishedStep, step.describe)

proc letSeasonBegin(people: People) =
  let world = people.world
  let season = tr("Season {season}", season = world.game.today.get.year.describeSeason)
  people.display.showBusy(Message(heading: gameName, text: season, isLine: true), noticeableTime)
  world.prepareSeason
  people.nameFirstSquads

proc perform*(year: WorldYear; step: DayStep) =
  ## Do a step from its beginning to its end.
  let people = year.people
  case step
  of clubsLiveOn: people.letClubsLive
  of playersLiveOn: people.letPlayersLive(year.doors)
  of boardsDecide: people.letBoardsDecide
  of nextMatchesAreTold: year.organizer.planner.tellNextMatches
  of matchesAreMoved, moreMatchesAreMoved: year.organizer.planner.showResults
  of countriesNameSquads: people.letCountriesNameSquads
  of clubsLookForPlayers:
    year.doors.whileDealing:
      people.tellDeadlines
      people.letClubsShop
  of squadsAreChecked: year.hasSquads = people.haveAllNamedSquads
  of talksGoOn:
    year.doors.whileDealing: people.letTalksGoOn
  of matchesArePlayed: year.matchDay.playDay
  of tablesAreOrdered: year.organizer.orderTables
  of awardsOfMonthAreGiven: people.giveMonthlyAwards
  of awardsOfMonthAreShown: people.showMonthlyAwards
  of awardsOfYearAreGiven: people.giveAnnualAwards
  of awardsOfYearAreShown: people.showAnnualAwards
  of seasonEnds: people.endSeason
  of booksAreClosed: year.world.closeBooks(people.display, year.doors)
  of newSeasonBegins: people.letSeasonBegin
  of competitionsGoOn: year.organizer.playToday
  of belgiansFinish: year.organizer.finishBelgium
  of dutchFinish: year.organizer.finishNetherlands
  of spaniardsFinish: year.organizer.finishSpain
  of newYearIsSaved, dayIsPlanned, menuOpens, menuCloses, seasonIsSaved, longGameIsSaved,
      dayEnds:
    miss(step)

proc playStep*(year: WorldYear) =
  ## Do the next step, and find out which one comes after it.
  let step = year.next.get
  year.perform(step)
  year.goOn(step)

method readDay(year: WorldYear): YearDay =
  let world = year.world
  template game: untyped = world.game
  let today = game.today.get
  result = YearDay(today: today, lastTurn: game.lastTurn.get(today),
                   lastSaved: world.lastSave.get(today), isCloseSeason: game.isCloseSeason,
                   hasPerson: game.hasLeader, plan: world.plan)
  for country, league in game.leagues:
    if league.isPlayed: result.leagues.incl country

method keepPlan(year: WorldYear; plan: DayPlan) = year.world.plan = plan

method lookAhead(year: WorldYear; today: Date): Outlook =
  let (world, key) = (year.world, year.people.display.pressedKey)
  Outlook(hasMatches: world.game.hasSeasonMatchLeft(today, world.fixturesOn),
          wantsMenu: key.isSome and key.get.toUpperAscii in menuKeys,
          hasMatchToday: world.game.hasPersonsMatch(today, world.fixturesOn),
          daysToCountry: world.game.countDaysToPersonsCountry(today, world.fixturesOn))

method hasPersonalMatch(year: WorldYear; date: Date): bool =
  year.world.game.hasPersonsMatch(date, year.world.fixturesOn)

method goesOnByDay(year: WorldYear): bool = year.isDayByDay

method hasEverybodyNamedSquads(year: WorldYear): bool = year.hasSquads

method turnPage(year: WorldYear; today: Date) =
  let (world, display) = (year.world, year.people.display)
  let tomorrow = today.dayAfter
  world.game.today = some(tomorrow)
  world.game.weekday = tomorrow.weekday
  inc world.game.daysPlayed
  if tomorrow.day == 1: world.beginMonth(tomorrow, year.people.kept)
  let note = display.lettering.showDay(tomorrow)
  display.addNote(note.page, note.area)
