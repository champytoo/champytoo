## Pages that ChampyToo shows by itself: players, shirts, searches and lists.

import std/[algorithm, deques, options, os, sequtils, sets, strutils, times]
import helpers/[displays, invented_worlds, own_games, own_display, suites]
import app/[clickables, controller, exchange, navigation, photos, player_input, window_display]
import io/[game_files, texts]
import play/everybody
import play/transfers/[search, transfers]
import sim/[clubs, games, players, random]
import sim/players/careers
import sim/matches/matches
import sim/teams/[availability, lineups, squads]
import sim/transfers/[deals, transfers]
import ui/[controls, display, game_options, lettering, list_pages, menus, messages, page,
           page_parts, player, squad]
import world/creation
import ui/managers as manager_pages
import ui/search as search_page
from sim/transfers/transfers as moves import nil
from ui/transfers as transfer_pages import TransferView, transferListPage
from helpers/folders import newFolder
from play/teams/squad as squad_play import listMembers
from sim/transfers/player_choices import listForLoan, offerContract
from ui/tactics as tactics_page import Tactics, tacticsPage

# --- The page of a player ---
# The page of a player: bugs of the original that ChampyToo does not have, and colors for skills.

const oneSeason = CareerSeason(year: 1997, club: some(ClubId(592)))

suite "bugs of the page of a player":
  test "a career that fills its page has no empty one after it":
    func count(seasons: int; hasEmptyPage: bool): int =
      CareerView(career: repeat(oneSeason, seasons), hasEmptyPage: hasEmptyPage).pageCount
    check [count(0, false), count(12, false), count(13, false), count(24, false)] == [1, 1, 2, 2]
    check [count(0, true), count(11, true), count(12, true), count(24, true)] == [1, 1, 2, 3]

  test "the worst form and morale have names":
    let page = newPage(new(Lettering))
    for hidesWorstMood in [false, true]:
      var shown = page
      shown.addPlayerSkills(games.Player(), age = 20, hidesWorstMood)
      for mood in ["Very Poor", "Very Low"]:
        check shown.strokes.anyIt(it.kind == textStroke and it.text == mood) != hidesWorstMood

suite "the colors of skills":
  func colorsOf(attribute: Attribute; label: string; scale: SkillScale): seq[PaletteColor] =
    ## What color the number at a label has when it is 1, 5, 6, 10, 11, 15, 16 and 20.
    result = @[]
    for skill in [1, 5, 6, 10, 11, 15, 16, 20]:
      var player = games.Player()
      player.attributes[attribute] = skill
      var page = newPage(new(Lettering))
      page.addPlayerSkills(player, age = 25, hidesWorstMood = false, scale)
      let texts = page.strokes.filterIt(it.kind == textStroke and it.color != photoBlack)
      for i, text in texts:
        if text.text.strip == label: result.add texts[i + 1].color

  const poorToGood = @[paleRed, paleRed, orange, orange, softYellow, softYellow, green, green]

  test "go from red to green":
    check colorsOf(passing, "Passing", redToGreen) == poorToGood

  test "go from red to cyan for who cannot tell green from orange":
    check colorsOf(passing, "Passing", redToCyan) == poorToGood[0 .. 5] & @[paleCyan, paleCyan]

  test "are the other way round where less is better":
    check colorsOf(injuryProneness, "Injury proneness", redToGreen) == poorToGood.reversed

  test "are only there if the player wants them":
    check colorsOf(passing, "Passing", noScale) == repeat(gold, 8)

# --- Shirts ---
# Giving out the numbers of the shirts with clicks, on the page of a team.

type Numbers = seq[Option[int]] ## of the players in the list, from the top

const
  (englishLeague, slot, someClub, first) = (0, 1, 1, 0) ## places in lists
  (one, two, three, four) = (0, 1, 2, 3) ## players in the list

proc readNumbers(world: World; team: ClubId): Numbers =
  world.listMembers(team).mapIt(world.game.clubs[team].findShirt(it.id))

proc giveNumbers(world: World; team: ClubId; numbers: Numbers) =
  ## Let only the first players in the list wear a number.
  template shirts: untyped = world.game.clubs[team].shirts
  for shirt in shirts.mitems: shirt.wearer = none(PlayerId)
  let members = world.listMembers(team)
  for place, number in numbers:
    if number.isSome: shirts[number.get].wearer = some(members[place].id)

proc visitSquad(before: Numbers; act: proc (clicker: Clicker) {.gcsafe.}): Numbers =
  ## The numbers of the first players in the list after somebody has done something on their page.
  ## `act` does the next thing, or nothing when that was all.
  let folder = newFolder()
  let numbers = new Numbers
  var hasBegun = false
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (newGameClicks.toDeque, newGameNames.toDeque)
    clicker.skipsNews = true
    clicker.decide = proc (clicker: Clicker) =
      if clicker.isAtMenu:
        clicker.numbers = [first].toDeque
        clicker.click(ord(squadsItem))
      elif not clicker.has(shirtTarget) and clicker.has(doneTarget): clicker.click(doneTarget)
      elif not hasBegun:
        world.giveNumbers(world.findLed.get, before)
        hasBegun = true
        clicker.click(doneTarget)
      else:
        let count = clicker.clicked.len
        clicker.act
        if clicker.clicked.len == count:
          numbers[] = world.readNumbers(world.findLed.get)[0 ..< before.len]
          clicker.leave
  discard folder.playWith(newAutosave(folder / "autosave"), Random(state: 1997), prepare,
                          gameFolder = inventedFolder)
  numbers[]

proc clickNumbers(before: Numbers; places: openArray[int]; button = leftButton): Numbers =
  ## The same after they have clicked these places.
  var places = places.toDeque
  before.visitSquad(proc (clicker: Clicker) =
    if places.len > 0: clicker.click(places.popFirst, button))

proc findGoals(picked: int): seq[int] =
  ## Where somebody without a mouse can go who has taken hold of this number.
  let goals = new seq[int]
  var isHeld = false
  discard visitSquad(@[some(1), some(2)], proc (clicker: Clicker) =
    if isHeld: goals[] = clicker.exchange.readControls.mapIt(it.number)
    else:
      isHeld = true
      clicker.clicked.add picked
      clicker.pickUp(picked))
  goals[]

suite "the page of a squad":
  test "has room for as many as a squad can hold":
    let world = newInventedWorld()
    let team = world.clubsOf(englishPremier)[0]
    world.letJoin(team)
    for id in world.game.players.ids:
      if world.game.players[id].isMadeUp: continue
      world.game.enterSquad(team, id)
    let members = world.listMembers(team)
    let squad = Squad(team: team, members: members,
                      notices: newSeq[Option[Notice]](members.len))
    let page = squadPage(readGameFonts().measure, world.game, squad)
    let numbers = page.targets.mapIt(it.number)
    check members.len == mostSquadPlayers
    check numbers.deduplicate.len == numbers.len
    for member in members: # his number, and his name
      check numbers.countIt(squad.findMember(it) == some(member.id)) == 2

proc findStart(page: Page): int =
  ## What is selected on a new page for whoever plays without a mouse.
  var clickables = Clickables()
  for target in page.targets: clickables.add target
  let shown = ShownPage(number: 1, opening: page.findOpening,
                        controls: clickables.listControls(OpenPages.default))
  var (controller, screen) = (Controller(), Screen(page: shown))
  for event in controller.rest(screen): screen.mouse = event.mouse
  controller.findSelected(screen).get.number

suite "where a page begins":
  test "is the first thing to choose if one has to be chosen, and not Done":
    let lettering = readGameFonts().measure
    var game = Game()
    game.managers.add Manager()
    game.humans.add Human(manager: ManagerId(0))
    for chosen in [{}, {england}]:
      check leaguesPage(lettering, chosen).findStart == 0
    check managerChoicePage(lettering, game, Pages(shown: 1, count: 1)).findStart == 0

  test "is the first item of a menu, which is Done only in the main menu":
    let (lettering, game) = (readGameFonts().measure, Game())
    for (menu, first) in [(managersMenu(), ord(reputationsItem)),
                          (optionsMenu(hasNewItems = true), ord(saveItem))]:
      let page = menuPage(lettering, game, menu)
      check page.targets.anyIt(it.number == doneTarget)
      check page.findStart == first
    var begun = game
    begun.today = some(Date(year: 1997, month: 7, day: 1))
    let menu = mainMenuPage(lettering, begun)
    check menu.findStart == ord(goOnItem)
    check menu.opening.guarded == some(ord(goOnItem)) # as Enter closes the pages before it

  test "is the first of what can be done about a player, or Done if that is nothing":
    var game = Game()
    game.clubs.add Club(englishShortName: "Town")
    game.players.add Player(secondName: "Lovelace", club: some(ClubId(0)))
    for (options, start) in [(@[listForLoan, offerContract], ord(listForLoan)), (@[], doneTarget)]:
      check ownPlayerPage(readGameFonts().measure, game, PlayerId(0), options).findStart == start

  test "is the first thing to change in the options":
    let lettering = readGameFonts().measure
    proc start(section: OptionsSection; isInGame: bool): int =
      optionsPage(lettering, Game(), section, OptionsView(isInGame: isInGame)).findStart
    check start(newGamesSection, isInGame = false) == ord(payRisesOption)
    check start(newGamesSection, isInGame = true) == doneTarget # as nothing can be changed
    check start(matchesSection, isInGame = true) == ord(speedOption)

  test "is the first transfer of a list that the player has opened, but not in the news":
    let lettering = readGameFonts().measure
    var game = Game()
    game.clubs.add Club(englishShortName: "Town")
    game.players.add Player(secondName: "Lovelace")
    let transfer = game.remember(moves.Transfer(date: Date(year: 1997, month: 7, day: 1)))
    game.players.add Player()
    var former = transfer
    former.transfer.player = PlayerId(1) # the number has gone to somebody else
    for (buttons, transfers, start) in [
        (@["Month"], @[transfer], some(0)), (@["Month"], @[], none(int)),
        (@[], @[transfer], none(int)), (@["Month"], @[former, transfer], some(1)),
        (@["Month"], @[former], none(int))]:
      let page = transferListPage(lettering, game, TransferView(
        title: "Transfers", subtitle: "July", buttonsWidth: 141, buttons: buttons,
        transfers: transfers), 1)
      let players = page.targets.filterIt(it.player.isSome).mapIt(it.number)
      check players.len == transfers.countIt(it != former)
      if start.isNone: check page.findStart notin players
      else: check page.findStart == players[0]

  test "is the first number of the tactics during a match, and before it the first name":
    var game = Game()
    game.players.add Player(secondName: "Lovelace")
    game.clubs.add Club(englishShortName: "Town")
    var tactics = Tactics(isOurs: true, lineup: Lineup(club: game.clubs[ClubId(0)], shirtsInUse: 1))
    tactics.lineup.club.shirts[1].wearer = some(PlayerId(0))
    for isPlaying in [false, true]:
      if isPlaying: tactics.lineup.appearances = some(default(array[1 .. shirtCount, Appearance]))
      let expected = if isPlaying: tactics_page.shirtTarget else: tactics_page.nameTarget
      check tacticsPage(readGameFonts().measure, game, tactics).findStart == expected

suite "a click on the number of a player":
  test "gives him the lowest free one if he has none":
    let before = @[some(1), none(int), some(3), none(int)]
    check before.clickNumbers([two]) == @[some(1), some(2), some(3), none(int)]
    check before.clickNumbers([four, two]) == @[some(1), some(4), some(3), some(2)]

  test "leaves him the one that he has":
    let before = @[some(5), none(int), some(3), none(int)]
    check before.clickNumbers([one, three]) == before

  test "does nothing if all are taken":
    let before = toSeq(1 .. shirtCount).mapIt(some(it)) & none(int)
    check before.clickNumbers([shirtCount]) == before

suite "a number that is dragged":
  test "can only go to the other numbers without a mouse":
    for picked in [two, shirtTarget]:
      let reached = findGoals(picked)
      check reached.len > 2
      check reached == toSeq(0 ..< reached.len) # the boxes of the players in the list

suite "a right click on a number":
  let before = @[some(1), none(int), some(3), none(int)]

  test "takes it away from the player who has it":
    let after = @[some(1), none(int), none(int), none(int)]
    check before.clickNumbers([three], rightButton) == after

  test "gives a player without one the lowest free one of a substitute":
    let after = @[some(1), some(12), some(3), some(13)]
    check before.clickNumbers([two, four], rightButton) == after
    check before.clickNumbers([two, two], rightButton) == before

  test "does nothing if all of the substitutes are taken":
    let full = toSeq(2 .. shirtCount).mapIt(some(it)) & none(int)
    check full.clickNumbers([shirtCount - 1], rightButton) == full

  test "does nothing among all numbers":
    check before.clickNumbers([shirtTarget + 2], rightButton) == before

# --- The search for players ---
# What the search for players does that is not the same in the original, or cannot be compared.

type Visitor = ref object of ReaderDisplay
  ## Somebody who takes a player off the shortlist while they look at the page of a club.
  world: World

const listedStep = 100 ## how far apart those on the shortlist are

func ownTeam(world: World): ClubId = world.clubsOf(englishPremier)[0]

proc newListWorld(): World =
  ## The first team has players from everywhere on its shortlist, one of them with an offer.
  result = newInventedWorld()
  let team = result.ownTeam
  result.letJoin(team)
  for i, place in result.game.clubs[team].shortlist.mpairs:
    place.player = some(PlayerId((i + 1) * listedStep))
  let bid = openBid(team, unlisted, result.game.today.get)
  result.deals.add Deal(player: PlayerId(listedStep), bids: @[bid])

proc scoutFor(display: ReaderDisplay; world: World): Scouting =
  Scouting(people: newPeople(world, display), last: LastSearch(), team: world.ownTeam)

proc countListed(page: Page): int =
  page.targets.countIt(it.number in firstClubTarget ..< firstClubTarget + playersPerPage)

method ask(visitor: Visitor; ignored: Option[int]): int =
  result = visitor.answers.popFirst
  if result != firstClubTarget: return
  let scouting = visitor.scoutFor(visitor.world)
  scouting.takeOffShortlist(visitor.world.game.clubs[visitor.world.ownTeam].shortlist[0].player.get)

method askForKey(visitor: Visitor; typed: string): TypedKey = TypedKey(kind: givesUp)

proc visit(target: int): seq[Page] =
  ## The pages that somebody sees who clicks this on the shortlist, and then leaves it.
  let world = newListWorld()
  let visitor = Visitor(lettering: newReader([]).lettering, world: world,
                        answers: [target, doneTarget].toDeque)
  visitor.searchPlayers(visitor.scoutFor(world), isShortlist = true)
  visitor.seen

suite "the search for players":
  test "asks about removing after another page too":
    # The original forgets it then, and opens the player's page.
    let world = newListWorld()
    let display = newReader([removeTarget, skillsTarget, doneTarget, firstPlayerTarget, noTarget,
                             doneTarget])
    display.searchPlayers(display.scoutFor(world), isShortlist = true)
    check display.seen.anyIt(it.targets.mapIt(it.number) == @[yesTarget, noTarget])

  test "looks at the shortlist again after the page of a club":
    let counts = visit(firstClubTarget).map(countListed)
    check counts.len == 2 and counts[1] == counts[0] - 1

  test "stays as it was if the player gives up the text to look for":
    func texts(page: Page): seq[string] =
      page.strokes.filterIt(it.kind == textStroke).mapIt(it.text)
    let pages = visit(firstQuestionTarget + ord(wordsQuestion))
    check pages.len == 3
    check "Text Search" in pages[1].texts
    check pages[2].texts == pages[0].texts

  test "finds the ages on the button":
    # The original's are wrong for most of them.
    let world = newListWorld()
    let scouting = newReader([]).scoutFor(world)
    scouting.look
    for (age, youngest, oldest) in [(from15To19, 15, 19), (from15To24, 15, 24),
                                    (from20To29, 20, 29), (from25To29, 25, 29)]:
      var criteria = usualCriteria(anywhere)
      criteria.age = age
      var found = Search(team: world.ownTeam, criteria: criteria).find(scouting)
      let ages = found.list(0, found.len).mapIt(world.game.players[it].age(world.game.today.get))
      check ages.allIt(it in youngest .. oldest)
      check oldest in ages and youngest + 1 in ages

# --- Lists of transfers ---
# What a list of transfers shows, by ChampyToo alone. `ttransfers.nim` compares the lists with
# the original's.

const
  firstPlayerControl = 10
  manyTexts = 1000

type Reader = ref object of Display
  ## Somebody who goes from a list to the page of a player and comes back. Meanwhile the club has
  ## changed, as it does when they put the player on the transfer list.
  game: ref Game
  team: ClubId
  titles: HashSet[string]
  others: seq[string]
  asked: int

method show(reader: Reader; page: Page) =
  for stroke in page.strokes:
    if stroke.kind == textStroke and stroke.size == title: reader.titles.incl stroke.text

method ask(reader: Reader; ignored: Option[int]): int =
  inc reader.asked
  if reader.asked > 1: return doneTarget
  var club = reader.game.clubs[reader.team]
  club.englishLongName = club.englishLongName & "" # a text of its own, as after a visit there
  reader.game.clubs[reader.team] = club
  for _ in 1 .. manyTexts: reader.others.add repeat('x', club.englishLongName.len) # in the old room
  firstPlayerControl

suite "a list of transfers that stays open":
  test "keeps the name of the club while the club changes":
    let (world, game) = (newInventedWorld(), new Game)
    let team = world.clubsOf(englishPremier)[0]
    game[] = world.game
    let name = game.clubs[team].englishLongName & ""
    game.clubs[team].englishLongName = name & "" # which has no more room than it needs
    let reader = Reader(lettering: readGameFonts().measure, game: game,
                        team: team)
    reader.showTeamTransfers(game[], @[], reader.team, isBySeason = true)
    check reader.titles == [name].toHashSet

# --- Folders ---
# The page of a folder, on which the player looks for something.

const
  firstRow = firstPickTarget
  longFolder = "/a/" & "Fußball/".repeat(40) & "the end"

func viewOf(path: string; count: int): PickView =
  ## A folder with so many others in it.
  result = PickView(title: "Look", path: path, pages: Pages(shown: 1, count: count.countPages))
  for number in 1 .. count: result.rows.add PickRow(name: "Folder " & $number, note: "Folder")

proc show(count: int; path = "/home"): Studio =
  ## A display with the page of a folder on it.
  result = newStudio()
  result.display.show(pickPage(result.display.lettering, viewOf(path, count)))
  result.display.finish

suite "the page of a folder":
  test "can be used with a controller":
    let studio = show(40)
    let controls = studio.controls
    var place = controls.filterIt(it.number == firstRow)[0]
    for number in firstRow ..< firstRow + rowsPerPage:
      check place.number == number
      let next = controls.findNext(place, down)
      require next.isSome
      place = next.get
    check place.number == doneTarget
    check controls.findNext(place, toRight).get.number == list_pages.nextTarget
    check controls.findNext(place, toLeft).get.number == list_pages.previousTarget

  test "calls the button to leave what it does":
    for canCancel in [false, true]:
      var view = viewOf("/home", 40)
      view.canCancel = canCancel
      let texts = pickPage(newStudio().display.lettering, view).strokes
        .filterIt(it.kind == textStroke).mapIt(it.text)
      check ("Cancel" in texts, "Done" in texts) == (canCancel, not canCancel)

  test "shows the end of a long path, whatever is in it":
    let page = pickPage(newStudio().display.lettering, viewOf(longFolder.readable, 1))
    let shown = page.strokes.filterIt(it.kind == textStroke and it.text.endsWith("the end"))
    require shown.len > 0
    check shown[0].text.startsWith("...") and shown[0].textX > 0
    check readable("Cafe\u0301 日本\n") == "Cafe 日本?"

# --- Pages while something is done ---
# Pages about something that is being done, and how long they can be seen.

const
  work = initDuration(milliseconds = 200)
  longWork = initDuration(seconds = 2)
  clicks = @[startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yesTarget,
            doneTarget] & @saveAndQuit

proc newBusyDisplay(exchange: exchange.Exchange; script: Script): WindowDisplay =
  newWindowDisplay(exchange, script, newPhotos(openGameFiles(inventedFolder), Random(state: 1)),
                   readGameFonts().measure)

proc measure(work, leastTime: Duration): Duration =
  ## How long a page about some work is seen before the next one comes.
  let script = newScript()
  let display = newBusyDisplay(newExchange(), script)
  display.showBusy(Message(text: "Saving", isLine: true), leastTime)
  let began = script.time
  script.letPass(work)
  display.show(newPage(display.lettering))
  script.time - began

suite "a page about something that is being done":
  test "stays for its least time, of which the work is a part":
    check measure(work, noticeableTime) == noticeableTime
    check measure(DurationZero, noticeableTime) == noticeableTime

  test "goes at once when the work has taken longer, or when it has no least time":
    check measure(longWork, noticeableTime) == longWork
    check measure(work, DurationZero) == work

  test "does not make the page after the next one wait":
    let script = newScript()
    let display = newBusyDisplay(newExchange(), script)
    display.showBusy(Message(text: "Saving", isLine: true), noticeableTime)
    for page in 1 .. 3:
      display.show(newPage(display.lettering))
      display.finish
    check script.time == noticeableTime

  test "comes for all that is done for a new game, but not where nothing has to be done":
    let folder = newFolder()
    let played = folder.playUntilClosed(newAutosave(folder / "autosave"), newGameNames,
                                        clicks, leaves = false, skipsNews = true,
                                        gameFolder = inventedFolder)
    for step in LoadingStep:
      check (played.clicker.findPages($step).len > 0) == (step notin emptySteps)
