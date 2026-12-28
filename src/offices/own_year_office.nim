## Who does what a day brings in a world.
##
## A step begins when somebody calls `playStep`, and it is over when that returns. So one can stop
## between two steps, and the days do not pile up as calls within calls.

import std/[options, strutils]
import ../mode/[competition_office, competitions_today, day_results, fixture_office, football_year,
                league_days, league_ends]
import ../sim/[calendar, days_ahead, teams]
import ../ui/[day_notes, display, months, notices]
import ../world/[bookkeeping, new_season]
import doors, own_associations, own_awards, own_backstage, own_books, own_club_days,
    own_competition_office, own_jobs, own_match_day, own_matches, own_people, own_player_days,
    own_prizes, own_season_end, own_transfer_office

type
  UnfinishedStep* = object of CatchableError
    ## It belongs to whoever runs the days: the menu, saving, and what `goOn` does by itself. The
    ## text is its name in words.
  OwnYearOffice* = ref object of YearOffice
    people: OwnPeople
    doors: Doors
    competitions: CompetitionOffice
    fixtures: FixtureOffice
    matches: OwnMatches
    next: Option[DayStep] ## the one that has begun, if there is a game
    hasSquads: bool ## Do all persons have the squads that they need, as far as was checked?

const menuKey = 'M'

template world(office: OwnYearOffice): World = office.people.world

proc newYearOffice*(people: OwnPeople; doors: Doors; day: OwnMatchDay;
                    letsBannedHolderPlay = false): OwnYearOffice =
  ## The matches are held as on the `day`.
  let (world, display) = (people.world, people.display)
  let competitions = world.newCompetitionOffice(display, doors)
  competitions.letsBannedHolderPlay = letsBannedHolderPlay
  competitions.mixesUpHosts = mixedUpHosts in people.mistakes
  doors.connectPrizes(display, competitions)
  OwnYearOffice(people: people, doors: doors, competitions: competitions,
                fixtures: competitions.fixtures,
                matches: world.newMatches(display, day, competitions))

proc newYearOffice*(people: OwnPeople; doors = newDoors()): OwnYearOffice =
  ## The same with matches that nobody has comments for.
  let (world, display) = (people.world, people.display)
  people.newYearOffice(doors, world.newMatchDay(
    display, world.newBackstage(display, doors), doors))

func nextStep*(office: OwnYearOffice): Option[DayStep] = office.next

method begin(office: OwnYearOffice; step: DayStep) = office.next = some(step)

proc resume*(office: OwnYearOffice; step: DayStep) =
  ## Go on in a game that was left before this step.
  let people = office.people
  people.onNewMarket: discard
  office.next = some(step)

func describe(step: DayStep): string =
  ## Its name in words, such as `matches are played`.
  result = ""
  for letter in $step:
    if letter in 'A' .. 'Z': result.add ' '
    result.add letter.toLowerAscii

proc miss(step: DayStep) {.noreturn.} =
  raise newException(UnfinishedStep, step.describe)

proc letSeasonBegin(people: OwnPeople) =
  let world = people.world
  people.display.showBusy(Message(heading: gameName, isLine: true,
                                  text: "Season " & world.game.today.get.year.describeSeason))
  world.prepareSeason
  people.nameFirstSquads

proc perform*(office: OwnYearOffice; step: DayStep) =
  ## Do a step from its beginning to its end.
  let people = office.people
  case step
  of clubsLiveOn: people.letClubsLive
  of playersLiveOn: people.letPlayersLive(office.doors)
  of boardsDecide: people.letBoardsDecide
  of nextMatchesAreTold: office.fixtures.tellNextMatches(people.display)
  of matchesAreMoved, moreMatchesAreMoved:
    office.fixtures.showResults(people.display)
  of countriesNameSquads: people.letCountriesNameSquads
  of clubsLookForPlayers:
    office.doors.whileDealing:
      people.tellDeadlines
      people.letClubsShop
  of squadsAreChecked: office.hasSquads = people.haveAllNamedSquads
  of talksGoOn:
    office.doors.whileDealing: people.letTalksGoOn
  of matchesArePlayed: office.matches.playDay
  of tablesAreOrdered: office.competitions.orderTables(people.display)
  of awardsOfMonthAreGiven: people.giveMonthlyAwards
  of awardsOfMonthAreShown: people.showMonthlyAwards
  of awardsOfYearAreGiven: people.giveAnnualAwards
  of awardsOfYearAreShown: people.showAnnualAwards
  of seasonEnds: people.endSeason
  of booksAreClosed: office.world.closeBooks(people.display, office.doors)
  of newSeasonBegins: people.letSeasonBegin
  of competitionsGoOn: office.competitions.playToday(people.display)
  of belgiansFinish: office.competitions.finishBelgium(people.display)
  of dutchFinish: office.competitions.finishNetherlands(people.display)
  of spaniardsFinish: office.competitions.finishSpain(people.display)
  of newYearIsSaved, dayIsPlanned, menuOpens, menuCloses, seasonIsSaved, longGameIsSaved,
      gameIsOver, dayEnds:
    miss(step)

proc playStep*(office: OwnYearOffice) =
  ## Do the next step, and find out which one comes after it.
  let step = office.next.get
  office.perform(step)
  office.goOn(step)

method readDay(office: OwnYearOffice): YearDay =
  let world = office.world
  template game: untyped = world.game
  let today = game.today.get
  result = YearDay(today: today, lastTurn: game.lastTurn.get(today),
                   lastSaved: world.lastSave.get(today), isCloseSeason: game.isCloseSeason,
                   hasPerson: game.hasLeader, plan: world.plan)
  for country, league in game.leagues:
    if league.isPlayed: result.leagues.incl country

method keepPlan(office: OwnYearOffice; plan: DayPlan) = office.world.plan = plan

method lookAhead(office: OwnYearOffice; today: Date): Outlook =
  let (world, key) = (office.world, office.people.display.pressedKey)
  Outlook(hasMatches: world.game.hasSeasonMatchLeft(today, world.fixturesOn),
          wantsMenu: key.isSome and key.get.toUpperAscii == menuKey,
          hasMatchToday: world.game.hasPersonsMatch(today, world.fixturesOn),
          daysToCountry: world.game.countDaysToPersonsCountry(today, world.fixturesOn))

method hasPersonalMatch(office: OwnYearOffice; date: Date): bool =
  office.world.game.hasPersonsMatch(date, office.world.fixturesOn)

method hasEverybodyNamedSquads(office: OwnYearOffice): bool = office.hasSquads

method leave(office: OwnYearOffice; title, text: string) =
  office.people.display.tell(Message(heading: gameName, title: title, text: text))
  office.doors.leave()

method turnPage(office: OwnYearOffice; today: Date) =
  let (world, display) = (office.world, office.people.display)
  let tomorrow = today.dayAfter
  world.game.today = some(tomorrow)
  world.game.weekday = tomorrow.weekday
  inc world.game.daysPlayed
  if tomorrow.day == 1: world.forgetMonth(tomorrow.month)
  let note = display.lettering.showDay(tomorrow)
  display.addNote(note.page, note.area)
