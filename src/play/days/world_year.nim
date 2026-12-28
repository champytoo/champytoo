## The football year of a world: what is done at each step of a day.
##
## A step begins when somebody calls `playStep`, and it is over when that returns. So one can stop
## between two steps, and the days do not pile up as calls within calls.

import std/[options, strutils]
import ../../sim/[calendar, days_ahead, teams]
import ../../ui/[day_notes, display, months, notices]
import ../../world/[bookkeeping, new_season]
import ../competitions/[competitions_today, league_days, league_ends, organizer, prizes]
import ../countries/associations
import ../managers/jobs
import ../matches/[day_results, match_day, match_host]
import ../teams/team_pages
import ../transfers/market_days
import ../doors
import awarding, closing_books, club_days, everybody, football_year, player_days, season_end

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
    hasSquads: bool ## Do all persons have the squads that they need, as far as was checked?

const menuKey = 'M'

template world(year: WorldYear): World = year.people.world

proc newWorldYear*(people: People; doors: Doors; host: MatchHost;
                   letsBannedHolderPlay = false): WorldYear =
  ## The `host` holds the matches.
  let (world, display) = (people.world, people.display)
  let organizer = world.newOrganizer(display, doors, people.kept)
  organizer.letsBannedHolderPlay = letsBannedHolderPlay
  doors.connectPrizes(display, organizer)
  WorldYear(people: people, doors: doors, organizer: organizer,
            matchDay: world.newMatchDay(display, host, organizer))

proc newWorldYear*(people: People; doors = newDoors()): WorldYear =
  ## The same with matches that nobody has comments for.
  let (world, display) = (people.world, people.display)
  people.newWorldYear(doors, world.newMatchHost(
    display, world.newTeamPages(display, doors), doors))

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
  people.display.showBusy(Message(heading: gameName, isLine: true,
                                  text: "Season " & world.game.today.get.year.describeSeason),
                          noticeableTime)
  world.prepareSeason
  people.nameFirstSquads

proc perform*(year: WorldYear; step: DayStep) =
  ## Do a step from its beginning to its end.
  let people = year.people
  case step
  of clubsLiveOn: people.letClubsLive
  of playersLiveOn: people.letPlayersLive(year.doors)
  of boardsDecide: people.letBoardsDecide
  of nextMatchesAreTold: year.organizer.planner.tellNextMatches(people.display)
  of matchesAreMoved, moreMatchesAreMoved:
    year.organizer.planner.showResults(people.display)
  of countriesNameSquads: people.letCountriesNameSquads
  of clubsLookForPlayers:
    year.doors.whileDealing:
      people.tellDeadlines
      people.letClubsShop
  of squadsAreChecked: year.hasSquads = people.haveAllNamedSquads
  of talksGoOn:
    year.doors.whileDealing: people.letTalksGoOn
  of matchesArePlayed: year.matchDay.playDay
  of tablesAreOrdered: year.organizer.orderTables(people.display)
  of awardsOfMonthAreGiven: people.giveMonthlyAwards
  of awardsOfMonthAreShown: people.showMonthlyAwards
  of awardsOfYearAreGiven: people.giveAnnualAwards
  of awardsOfYearAreShown: people.showAnnualAwards
  of seasonEnds: people.endSeason
  of booksAreClosed: year.world.closeBooks(people.display, year.doors)
  of newSeasonBegins: people.letSeasonBegin
  of competitionsGoOn: year.organizer.playToday(people.display)
  of belgiansFinish: year.organizer.finishBelgium(people.display)
  of dutchFinish: year.organizer.finishNetherlands(people.display)
  of spaniardsFinish: year.organizer.finishSpain(people.display)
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
          wantsMenu: key.isSome and key.get.toUpperAscii == menuKey,
          hasMatchToday: world.game.hasPersonsMatch(today, world.fixturesOn),
          daysToCountry: world.game.countDaysToPersonsCountry(today, world.fixturesOn))

method hasPersonalMatch(year: WorldYear; date: Date): bool =
  year.world.game.hasPersonsMatch(date, year.world.fixturesOn)

method hasEverybodyNamedSquads(year: WorldYear): bool = year.hasSquads

method turnPage(year: WorldYear; today: Date) =
  let (world, display) = (year.world, year.people.display)
  let tomorrow = today.dayAfter
  world.game.today = some(tomorrow)
  world.game.weekday = tomorrow.weekday
  inc world.game.daysPlayed
  if tomorrow.day == 1: world.forgetMonth(tomorrow.month)
  let note = display.lettering.showDay(tomorrow)
  display.addNote(note.page, note.area)
