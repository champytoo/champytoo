## Games that go beyond what the original had room for: more leagues, people and years.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils]
import helpers/[differences, displays, invented_worlds, own_games, suites]
import io/game_files
import play/doors
import play/days/[everybody, football_year]
import play/managers/manager_pages
import sim/[games, name_book, random, teams]
import sim/competitions/competition_ranks
import sim/countries/tournaments
import sim/managers/[manager_tables, manager_years]
import sim/players/careers
import ui/[competition_menus, display, lettering, letters, managers, menus, page, page_parts]
import world/[bookkeeping, creation, game_store, jobs, soundness, worlds]
from helpers/folders import newFolder

# --- All leagues ---
# A game with the leagues of all nine countries, where the original has room for three.

const
  everywhere = {Country.low .. Country.high}
  (slot, someClub) = (1, 1)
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
    let withAll = @[startTargets[newGameItem]] & toSeq(0 ..< leaguesInOrder.len) & doneTarget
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
    let world = World()
    world.playerAnnals.add PlayerAnnals(career: career)
    check readSavedGame(world.toSavedGame("long")).playerAnnals[PlayerId(0)].career == career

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
