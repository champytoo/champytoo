## Games that go beyond what the original had room for: more leagues, people and years.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils]
import helpers/[differences, displays, invented_worlds, own_games, suites]
import io/game_files
import play/doors
import play/days/[awards, everybody, football_year]
import play/managers/manager_pages
import play/teams/opened_pages
import play/transfers/transfers
import sim/[games, name_book, random, teams]
import sim/competitions/[awards, competition_ranks]
import sim/countries/tournaments
import sim/managers/[manager_tables, manager_years]
import sim/players/careers
import sim/transfers/transfers
import ui/[awards, club_info, competition_menus, controls, display, lettering,
           letters, managers, menus, names, page, page_parts, wording]
import world/[bookkeeping, creation, game_store, jobs, record_books, soundness, worlds]
from helpers/folders import newFolder

# --- All leagues ---
# A game with the leagues of all nine countries, where the original has room for three.

const
  everywhere = {Country.low .. Country.high}
  (slot, someClub) = (1, 0)
  wanders = 150

func countManaged(game: Game): tuple[clubs, managed: int] =
  result = (0, 0)
  for id, club in game.clubs:
    if game.isPlayed(id) and not club.isNational:
      inc result.clubs
      result.managed += ord(club.manager.isSome)

proc create(leagues: set[Country]): World =
  create(NewWorld(leagues: leagues, random: Random(state: 1997),
                  readOfficial: openOfficial(inventedFolder)))

suite "a game with more leagues than the original can have":
  test "goes through a whole season, and can be saved":
    let world = create(everywhere)
    let doors = newDoors()
    doors.enterHallOfFame = proc (people: seq[BestManager]) = discard
    let year = world.newPeople(newQuietDisplay(readGameFonts().measure)).newWorldYear(doors)
    year.goOnAfterStart(isSavedGame = false)
    while world.game.seasonsBegun < 2:
      try: year.playStep
      except UnfinishedStep: year.goOn(year.nextStep.get)
    check world.findFault == ""
    for country, league in world.game.leagues:
      for division in league.divisions: check world.campaigns[division].finals.len > 0
    let file = newFolder() / "saved"
    world.save("Everywhere", file)
    check restore(file).game.countLeagues == everywhere.len

  test "has more managers, so that as many clubs have one as with three leagues":
    let (few, many) = (create({england, italy, spain}).game, create(everywhere).game)
    check few.managers.len < many.managers.len
    check many.countManaged.clubs - many.countManaged.managed <= many.countManaged.clubs div 10

  test "has a place for each country in the menus, and any page can be opened":
    let folder = newFolder()
    let withoutLeague = @[startTargets[newGameItem], doneTarget, doneTarget]
    let withAll = toSeq(0 ..< leaguesInOrder.len) & doneTarget
    let played = folder.playUntilClosed(newAutosave(folder / "autosave"), newGameNames,
      withoutLeague & withAll & @[slot, someClub, yesTarget, doneTarget, ord(competitionsItem),
                                  ord(portugueseTopic)],
      wanders = wanders, skipsNews = true, gameFolder = inventedFolder)
    check played.world.game.countLeagues == everywhere.len
    check played.clicker.findPages("must have at least one league").len > 0
    check played.clicker.findPages("Game With Nine Leagues").len > 0
    check played.clicker.findPages("Portuguese Competition").len > 0

suite "chance":
  test "reaches the end of lists that are longer than any of the original":
    const (count, drawn) = (100_000, 1000)
    var random = Random(state: 1)
    let places = toSeq(1 .. drawn).mapIt(random.below(count))
    check places.min < count div 10 and places.max >= count - count div 10
    check places.countIt(it < count div 2) in drawn * 2 div 5 .. drawn * 3 div 5

# --- Many people ---
# More people in one game than the sixteen that the original had room for.

const people = peoplePerPage + 5

type Leader = ref object of Display
  clicks: Deque[int]
  pages: seq[Page]

method show(display: Leader; page: Page) = display.pages.add page

method ask(display: Leader; ignored: Option[int]): int = display.clicks.popFirst

method isTold(display: Leader; message: Message): bool = false

proc newWorld(): World =
  create(NewWorld(leagues: {england}, random: Random(state: 1997),
                  readOfficial: openOfficial(inventedFolder)))

proc letJoin(world: World; count: int) =
  ## Let so many people lead a club each.
  let clubs = toSeq(world.game.clubs.ids).filterIt(world.game.isReal(it) and
    not world.game.isNational(it) and world.game.clubs[it].manager.isSome)
  for i in 1 .. count:
    world.join(clubs[i], world.game.newManager(clubs[i], "Person", $i), News())

suite "many people in one game":
  test "are saved with it, and can leave again":
    let world = newWorld()
    world.letJoin(people)
    check world.game.humans.len == people
    check world.findFault == ""
    check findDifference(readSavedGame(world.toSavedGame("many"))[], world[]) == ""
    world.retire(world.game.humans[HumanId(3)].manager)
    check world.game.humans.len == people - 1
    check world.findFault == ""

  test "say who they are on more than one page":
    let world = newWorld()
    world.letJoin(people)
    let display = Leader(lettering: readGameFonts().measure,
                         clicks: [nextPeople, nextPeople, 2].toDeque)
    let chosen = display.chooseManager(world.game)
    check chosen == some(world.game.humans[HumanId(peoplePerPage + 2)].manager)
    check display.pages[0].targets.countIt(it.number < peoplePerPage) == peoplePerPage
    check display.pages[^1].targets.countIt(it.number < peoplePerPage) == people - peoplePerPage

  test "can all look for a team, but not with the original's limit":
    let world = newWorld()
    world.letJoin(mostHumans)
    check world.game.requestVacantTeam(mostHumans + 1).newManager.isSome
    check world.game.requestVacantTeam(mostHumans + 1, mostHumans).newManager.isNone

# --- Long careers ---
# Careers that last for longer than the original has room for.

suite "long careers":
  test "keep all seasons, however many they are, and in a saved game too":
    const years = 1998 .. 2060
    var player = Player(club: some(ClubId(0)))
    var career: Career
    for year in years:
      player.domesticSeason.games = year mod 40
      career.noteSeason(player, year)
    check career.len == years.len
    check (career[0].year, career[^1].year) == (years.b, years.a)
    let world = newWorld()
    world.playerAnnals[PlayerId(0)].career = career
    check readSavedGame(world.toSavedGame("long")).playerAnnals[PlayerId(0)].career == career

# --- Long games ---
# What the pages show of a past of more seasons than they have lines.

const seasonsAgo = 19

proc newOldWorld(): World =
  ## A world after so many seasons, each with a finish of all clubs and an award.
  result = newInventedWorld({england})
  let division = result.game.famous[englishPremier]
  result.campaigns[division].entrants = result.clubsOf(englishPremier)
  let writers = Winner(firstName: "Ada", secondName: "Lovelace")
  for year in 0 .. seasonsAgo:
    template game: untyped = result.game
    var awards = AnnualAwards(season: some(game.season))
    for country in awards.countries.mitems: country.divisions.setLen(4)
    if year == 0: awards.countries[england].players[byWriters] = writers
    result.trophies.seasons.insert awards
    if year == seasonsAgo: return
    for id in game.clubs.ids:
      game.clubs[id].newest = LeaguePlace(season: game.season, place: 1 + year)
      result.closeSeason(id)
    inc game.season

func says(page: Page; text: string): bool =
  page.strokes.anyIt(it.kind == textStroke and text in it.text)

suite "a game of many seasons":
  test "keeps all seasons of a club, on pages that the player can turn":
    let world = newOldWorld()
    let club = world.clubsOf(englishPremier)[0]
    check world.clubAnnals[club].past.len == seasonsAgo
    let display = newReader([ord(competitionTopic), earlierSeasonsTarget, earlierSeasonsTarget,
                             laterSeasonsTarget, doneTarget])
    world.showClubInfo(display, newDoors(), club, {})
    let (first, last) = (describeSeason(world.game.firstSeason), describeSeason(world.game.season))
    let pages = display.seen[1 .. ^1]
    check pages.mapIt(it.says(last)) == [true, false, false, true]
    check pages.mapIt(it.says(first)) == [false, true, true, false]
    check pages[1].says("1st") and not pages[0].says("1st")
    # A controller turns these pages first, and then goes to the next topic.
    let onward = pages.mapIt(it.targets.filterIt(toNextPage in it.turnings).mapIt(it.number))
    check onward[0 .. 1] == @[@[earlierSeasonsTarget], @[ord(attendanceTopic)]]

  test "keeps all awards":
    let world = newOldWorld()
    let display = newReader([ord(pastByWriters), earlierSeasons, ord(thisSeason), doneTarget])
    display.showAnnualAwards(world.game, world.listSeasonAwards)
    check display.seen.mapIt(it.says("Ada Lovelace")) == [false, false, true, false]
    check display.seen.mapIt(it.targets.anyIt(it.number == earlierSeasons)) ==
      [false, true, true, false]

  test "keeps the managers of the month, also those who have retired":
    let world = newOldWorld()
    let (id, club) = (ManagerId(1), world.clubsOf(englishPremier)[0])
    let name = world.game.managers[id].secondName
    world.game.today = some(Date(year: world.game.season + 1, month: 7, day: 1))
    world.trophies.months[8][england][0] = some(MonthlyAward(manager: id, club: club))
    world.prepareSeason
    check world.trophies.months[8][england][0].isNone
    let kept = readSavedGame(world.toSavedGame("long"))
    for isHere in [true, false]:
      if not isHere: kept.game.managers[id].secondName = "Newcomer"
      let display = newReader([earlierSeasons, laterSeasons, doneTarget])
      display.showMonthlyAwards(kept.game, kept.listSeasonMonths)
      check display.seen.mapIt(it.says(name & "/")) == [false, true, false]
      check display.seen[1].targets.anyIt(it.manager == some(id)) == isHere

  test "keeps all transfers, also of players who have retired":
    let world = newOldWorld()
    let (club, other) = (world.clubsOf(englishPremier)[0], world.clubsOf(englishPremier)[1])
    let id = PlayerId(1)
    let name = world.game.players[id].fullName
    let moved = Date(year: world.game.firstSeason, month: 9, day: 1)
    world.game.today = some(moved)
    world.transfers.add Transfer(date: moved, player: id, oldClub: other, newClub: club,
                                 kind: listed, fee: 100_000)
    world.closeTransfers(world.game, id, {})
    world.game.players[id].secondName = "Newcomer"
    check world.transfers.allIt(it.player != id) and world.pastTransfers.len == 1
    let kept = readSavedGame(world.toSavedGame("long"))
    check kept.listTransfers == world.listTransfers
    kept.game.today = some(Date(year: kept.game.season, month: 9, day: 1))
    let display = newReader([1, 2, 2, 0, doneTarget]) # to the season before, on from there, back
    display.showTeamTransfers(kept.game, kept.listTransfers, club, isBySeason = true)
    check display.seen.mapIt(it.says(name)) == [false, false, false, true, false]
    # A year back, a year on, and on from the last month, which leads to the July of the first year.
    let lists = newReader([0, 3, 2, 2, 2, doneTarget])
    lists.showMonths(kept.game, kept.listTransfers, britishTransfers, keepsWrongYear = false)
    check lists.seen.mapIt(it.says(name)) == [false, false, false, false, false, true]

  test "has no buttons to turn pages as long as one is enough":
    let world = newInventedWorld({england})
    let display = newReader([ord(competitionTopic), doneTarget])
    world.showClubInfo(display, newDoors(), world.clubsOf(englishPremier)[0], {})
    check display.seen[^1].targets.allIt(it.number != earlierSeasonsTarget)

suite "the lists of transfers":
  test "give each month its right year":
    let months = findMonths(@[], Date(year: 1998, month: 3, day: 9))
    check not months.hasMoreThanAYear
    for (steps, step, month, year) in [(1, 1, 4, 1997), (9, 1, 12, 1997), (10, 1, 1, 1998),
                                       (12, 1, 3, 1998), (2, -1, 1, 1998), (3, -1, 12, 1997),
                                       (11, -1, 4, 1997)]:
      var shown = months.last
      for _ in 1 .. steps: shown = months.turn(shown, step)
      check monthOf(shown) == CalendarMonth(year: year, month: month)

  test "go back to the first transfer of the game, by years too":
    let first = PastTransfer(transfer: moves.Transfer(date: Date(year: 1997, month: 7, day: 20)))
    let months = findMonths(@[first], Date(year: 2003, month: 3, day: 9))
    check months.hasMoreThanAYear
    for (steps, step, month, year) in [(1, -12, 3, 2002), (5, -12, 3, 1998), (6, -12, 7, 1997),
                                       (1, 12, 3, 2003), (1, 1, 7, 1997)]:
      var shown = months.last
      for _ in 1 .. steps: shown = months.turn(shown, step)
      check monthOf(shown) == CalendarMonth(year: year, month: month)
    let seasons = findSeasons(@[first], Date(year: 2003, month: 3, day: 9))
    check seasons == Span(first: 1997, last: 2002)

# --- Moved years ---
# A world in another year than it was played to.

const noYear = 1900

func move[T](value: var T; name: string; years: int) =
  ## Change every year in a value. They are in fields that are called so, and in those with the
  ## season that began in that year. 1900 and those before it stand for no year.
  when T is int:
    if name in ["year", "season", "firstSeason"] and value > noYear:
      value += years
  elif T is Option:
    if value.isSome: value.get.move(name, years)
  elif T is seq | array:
    for item in value.mitems: item.move(name, years)
  elif T is object | tuple and not (T is NameBook):
    for part, field in fieldPairs(value): field.move(part, years)

func moveBy*(world: World; years: int) =
  ## Let everything have happened so many years later. What the calendar has next stays the same if
  ## that is a multiple of four, apart from the days of the week.
  let notes = world.managerNotes # They have the number of the season in place of its year.
  world[].move("", years)
  for id, own in world.managerNotes.items.mpairs:
    for number, note in own.mpairs: note.season = notes.items[id][number].season
  world.game.weekday = world.game.today.get.weekday

# --- Later years ---
# Seasons long after those that the original plays, which ended in 2026.

const
  lastMonth = Date(year: 1998, month: 7, day: 1)
  later = 32 ## years, a multiple of four: the World Cups are played in even years as before

proc playMonth(year: WorldYear; world: World) =
  ## Go on until the first day of the next month, and see whether the world still hangs together.
  let month = world.game.today.get.month
  while world.game.today.get.month == month:
    let step = year.nextStep.get
    try: year.perform(step)
    except UnfinishedStep: discard # the main menu, and saving the game
    year.goOn(step)
  let fault = world.findFault
  doAssert fault == "", "on " & $world.game.today.get & fault

func listWinners(world: World; year: int): seq[FamousCompetition] =
  ## The famous competitions that somebody has won in a year.
  result = @[]
  for name, id in world.game.famous:
    if world.campaigns[id].finals.anyIt(it.year == year and it.winner.isSome): result.add name

suite "a season after 2026":
  test "is played to its end, and the next one begins":
    let world = newWorldOn(lastMonth)
    world.moveBy(later)
    let year = world.newYear
    year.goOnAfterStart(isSavedGame = true)
    let first = world.game.today.get.year
    while world.game.season <= first: year.playMonth(world)
    check world.game.season == first + 1
    let winners = world.listWinners(first + 1)
    for name in [englishPremier, faCup, championsLeague, uefaCup]: check name in winners
    check findDifference(readSavedGame(world.toSavedGame("later"))[], world[]) == ""
