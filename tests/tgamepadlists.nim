## How a controller finds its way on the pages: in lists, on a new page, and from page to page.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils]
import helpers/[invented_worlds, own_games, suites]
import app/[clickables, controller, exchange, player_input]
import sim/[clubs, games, random]
import sim/players/careers
import sim/competitions/[standings, tables]
import sim/teams/team_kinds
import ui/[club_info, competition_tables, controls, credits, display, lettering, menus, page,
           page_parts, player, squad, team_choice]
from helpers/folders import newFolder

# --- Lists ---
# A controller in the lists of a page: from row to row, to the ends, and from page to page.

suite "a page that a shoulder button leads to":
  const
    (pageButtons, leftList, rightList) = (90, 100, 200) # numbers
    (listTop, rowHeight, listLength) = (100, 20, 5)

  func page(number, rowsLeft, rowsRight: int; name = "teams"): ShownPage =
    ## Two columns of teams with buttons below to turn the pages.
    result = ShownPage(number: number, opening: Opening(screen: name, start: some(leftList)))
    for (first, x, count) in [(leftList, 0, rowsLeft), (rightList, 300, rowsRight)]:
      for row in 0 ..< count:
        result.controls.add Control(number: first + row, x: x, y: listTop + row * rowHeight,
                                    width: 300, height: rowHeight)
    for i, turning in [toPreviousPage, toNextPage]:
      result.controls.add Control(number: pageButtons + i, x: 200 + 100 * i, y: 210, width: 100,
                                  height: 30, turnings: {turning})

  func pageOf(number, rowsLeft, rowsRight: int): ShownPage =
    ## The same with buttons that the left and the right lead to from the end of a row.
    result = page(number, rowsLeft, rowsRight)
    for control in result.controls.mitems:
      control.isEntry = control.number >= leftList
      swap(control.turnings, control.sideways)

  proc show(controller: var Controller; screen: var Screen; page: ShownPage): int =
    ## The number of what is selected when the page is there.
    screen.page = page
    for event in controller.rest(screen): screen.mouse = event.mouse
    controller.findSelected(screen).get.number

  proc push(controller: var Controller; screen: var Screen; button: Command) =
    for event in controller.press(screen, button): screen.mouse = event.mouse

  test "has the same row selected, or the last while there is no such row":
    var (controller, screen) = (Controller(), Screen())
    check controller.show(screen, page(1, listLength, listLength)) == leftList
    for command in [rightCommand, downCommand, downCommand, downCommand]:
      controller.push(screen, command)
    controller.push(screen, nextPageCommand)
    check controller.show(screen, page(2, listLength, listLength)) == rightList + 3
    controller.push(screen, nextPageCommand)
    check controller.show(screen, page(3, listLength, 2)) == rightList + 1
    controller.push(screen, nextPageCommand)
    check controller.show(screen, page(4, 3, 0)) == leftList + 2
    controller.push(screen, previousPageCommand)
    check controller.show(screen, page(5, listLength, listLength)) == rightList + 3
    for button in [topCommand, nextPageCommand]: controller.push(screen, button)
    check controller.show(screen, page(6, 3, 0)) == leftList + 2 # and not the nearest

  test "is the one beside it for who goes on to the left or the right":
    var (controller, screen) = (Controller(), Screen())
    check controller.show(screen, pageOf(1, listLength, listLength)) == leftList
    for command in [downCommand, rightCommand, rightCommand]: controller.push(screen, command)
    check controller.show(screen, pageOf(2, listLength, listLength)) == leftList + 1
    controller.push(screen, leftCommand)
    check controller.show(screen, pageOf(3, listLength, listLength)) == rightList + 1
    controller.push(screen, rightCommand)
    check controller.show(screen, pageOf(4, 1, 0)) == leftList # the last row of a shorter list
    check controller.press(screen, nextPageCommand).len == 0 # That may lead to something else.

  test "stays where it is while the direction is held at the end of a row":
    var (controller, screen) = (Controller(), Screen())
    discard controller.show(screen, pageOf(1, listLength, 0))
    let turned = controller.press(screen, rightCommand)
    check turned.anyIt(it.mouse.buttons == {nextPageButton})
    check controller.update(screen, seconds = 1).len == 0

  test "has the new row selected, if the player has gone to another":
    var (controller, screen) = (Controller(), Screen())
    discard controller.show(screen, page(1, listLength, listLength))
    for button in [downCommand, downCommand, nextPageCommand]: controller.push(screen, button)
    check controller.show(screen, page(2, 1, 0)) == leftList
    controller.push(screen, nextPageCommand)
    check controller.show(screen, page(3, listLength, 0)) == leftList + 2
    for button in [upCommand, previousPageCommand]: controller.push(screen, button)
    check controller.show(screen, page(4, listLength, 0)) == leftList + 1

  test "has the same row selected if it has another name, but other new pages begin anew":
    var (controller, screen) = (Controller(), Screen())
    discard controller.show(screen, page(1, listLength, 0, "one table"))
    for button in [downCommand, nextPageCommand]: controller.push(screen, button)
    check controller.show(screen, page(2, listLength, 0, "another table")) == leftList + 1
    controller.push(screen, actionCommand)
    screen.mouse.buttons = {}
    check controller.show(screen, page(3, listLength, 0, "a team")) == leftList

suite "the triggers":
  func row(number, x, y: int; height = 20): Control =
    Control(number: number, x: x, y: y, width: 90, height: height)
  # Two columns with a row in the first that cannot be chosen, below a bar and above another.
  let screen = Screen(page: ShownPage(controls: @[
    row(1, 0, 10, height = 31), row(2, 0, 100), row(3, 0, 121, height = 21), row(4, 0, 163),
    row(5, 100, 100), row(6, 100, 121), row(9, 0, 400, height = 31)]))
  proc jump(x, y: int; button: Command): (int, int) =
    var (controller, screen) = (Controller(), screen)
    screen.mouse = MouseState(x: x, y: y)
    let mouse = controller.press(screen, button)[^1].mouse
    (mouse.x, mouse.y)

  test "go to the top and the bottom of the column that is selected":
    check jump(10, 130, bottomCommand) == screen.page.controls[3].middle
    check jump(10, 170, topCommand) == screen.page.controls[1].middle
    check jump(150, 105, bottomCommand) == screen.page.controls[5].middle
    check jump(10, 105, topCommand) == screen.page.controls[1].middle

  test "stay on what is in no list":
    for command in [topCommand, bottomCommand]:
      check jump(10, 15, command) == screen.page.controls[0].middle

suite "the directions in a list":
  # Two columns of teams, the second with a row less, and two buttons above and below.
  func row(number, x, y: int; width = 90): Control =
    Control(number: number, x: x, y: y, width: width, height: 20, isEntry: true)
  func button(number, x, y: int): Control =
    Control(number: number, x: x, y: y, width: 100, height: 30)
  let screen = Screen(page: ShownPage(controls: @[
    button(1, 0, 10), button(2, 100, 10), button(3, 0, 300), button(4, 100, 300),
    row(10, 0, 100), row(11, 0, 120), row(12, 0, 140), row(20, 100, 100), row(21, 100, 120)]))

  let lonely = Screen(page: ShownPage(controls: screen.page.controls.filterIt(it.isEntry)))

  proc walk(screen: Screen; start: int; buttons: varargs[Command]): seq[int] =
    ## The numbers of what is selected after each button.
    result = @[]
    var (controller, screen) = (Controller(), screen)
    let first = screen.page.controls.filterIt(it.number == start)[0].middle
    (screen.mouse.x, screen.mouse.y) = (first.x, first.y)
    for button in buttons:
      for event in controller.press(screen, button): screen.mouse = event.mouse
      result.add controller.findSelected(screen).get.number

  test "lead to the buttons beyond its ends":
    check screen.walk(11, upCommand, upCommand, downCommand) == [10, 1, 10]
    check screen.walk(11, downCommand, downCommand, upCommand) == [12, 3, 12]
    check screen.walk(21, downCommand) == [4] # and not to the longer column

  test "go from one end to the other where nothing is beyond":
    check lonely.walk(10, downCommand, downCommand, downCommand) == [11, 12, 10]
    check lonely.walk(20, upCommand, upCommand, upCommand) == [21, 20, 21]
    check screen.walk(10, rightCommand, rightCommand) == [20, 10] # the buttons are above and below
    check screen.walk(11, leftCommand, leftCommand) == [21, 11]
    var other = screen
    other.page.controls.add Control(number: 5, x: 200, y: 130, width: 40, height: 30)
    check other.walk(10, rightCommand, rightCommand) == [20, 5]

  test "lead up from the first row to a button below the list, if there is none above":
    var other = lonely
    other.page.controls.add button(3, 0, 300)
    check other.walk(10, upCommand, downCommand, downCommand) == [3, 10, 11]
    check other.walk(20, upCommand, upCommand) == [3, 12]

  test "lead to the next entry also if that is narrower":
    var uneven = lonely
    for control in uneven.page.controls.mitems:
      control.isEntry = true
      if control.number == 11: control.width -= 40
    check uneven.walk(10, downCommand, downCommand, upCommand) == [11, 12, 11]

  test "lead to each row also if they lie over each other by a pixel":
    let rows = toSeq(0 .. 4).mapIt(Control(number: it, y: 21 * it, width: 90, height: 22,
                                           isEntry: true))
    let screen = Screen(page: ShownPage(controls: rows))
    check screen.walk(0, downCommand, downCommand, downCommand, downCommand) == [1, 2, 3, 4]
    check screen.walk(4, upCommand, upCommand, upCommand, upCommand) == [3, 2, 1, 0]

  test "lead to the next column also from a row that it does not have":
    check screen.walk(12, rightCommand) == [21]

  test "lead from one edge of the screen to the other":
    check screen.walk(4, downCommand, upCommand) == [2, 4]
    check screen.walk(1, upCommand, downCommand) == [3, 1]
    check screen.walk(2, rightCommand, leftCommand) == [1, 2]
    check screen.walk(3, leftCommand, rightCommand) == [4, 3]
    let single = Screen(page: ShownPage(controls: @[button(1, 0, 10), button(2, 0, 100)]))
    check single.walk(1, rightCommand, leftCommand) == [1, 1] # there is only one in the row

  test "lead to the side where the player went before, if two are as close as each other":
    # Four boxes above three, each of which begins below the middle of one.
    var controls = @[0, 1, 2, 3].mapIt(button(it, 100 * it, 100))
    controls.add @[0, 1, 2].mapIt(button(10 + it, 50 + 100 * it, 200))
    controls[^2].width -= 3 # so that its middle is a little further away
    let screen = Screen(page: ShownPage(controls: controls))
    check screen.walk(0, rightCommand, downCommand) == [1, 11]
    check screen.walk(3, leftCommand, downCommand) == [2, 11]
    check screen.walk(10, rightCommand, upCommand) == [11, 2]
    check screen.walk(12, leftCommand, upCommand, downCommand) == [11, 1, 10]

  test "stay in the column where the player was, past a button that is as wide as all":
    let controls = @[button(1, 0, 0), button(2, 0, 100), button(3, 300, 0), button(4, 300, 100),
                     Control(number: 5, y: 150, width: 400, height: 30)]
    let screen = Screen(page: ShownPage(controls: controls))
    check screen.walk(3, upCommand, upCommand, upCommand) == [5, 4, 3]
    check screen.walk(1, upCommand, upCommand, upCommand) == [5, 2, 1]
    check screen.walk(4, downCommand, downCommand, downCommand) == [5, 3, 4]
    check screen.walk(2, downCommand, downCommand, downCommand) == [5, 1, 2]
    # Also when the player has just come from the other side:
    check screen.walk(4, leftCommand, downCommand, downCommand) == [2, 5, 1]
    check screen.walk(1, rightCommand, upCommand, upCommand) == [3, 5, 4]
    check screen.walk(4, downCommand, upCommand, leftCommand, downCommand, upCommand) ==
      [5, 4, 2, 5, 2]

  test "stop at the last row of the screen as long as they are held, or drag something":
    var (controller, screen) = (Controller(), screen)
    (screen.mouse.x, screen.mouse.y) = (10, 130)
    for event in controller.press(screen, downCommand): screen.mouse = event.mouse
    for _ in 1 .. 5:
      for event in controller.update(screen, 1.0): screen.mouse = event.mouse
    check controller.findSelected(screen).get.number == 3
    for event in controller.press(screen, actionCommand): screen.mouse = event.mouse
    check controller.press(screen, downCommand).len == 0 # with something that is dragged

# --- New pages ---
# What a controller selects on the pages of a played game: first, and in the list of a squad.

const
  someMember = nameTarget + 3
  tour = [ ## what is selected on a page, and what is clicked there then
    (ord(goOnItem), ord(squadsItem)),
    (0, 0), # in the list of teams
    (shirtBoxTarget, someMember),
    (doneTarget, doneTarget), # the page of the player
    (someMember, doneTarget),
    (0, doneTarget), # the team that was clicked
    (ord(squadsItem), ord(optionsItem)), # back in the main menu
    (ord(saveItem), doneTarget),
    (ord(optionsItem), ord(squadsItem)),
    (0, 0),
    (shirtBoxTarget, doneTarget)]

proc followTour(): tuple[selected: seq[int]; pages: seq[ShownPage]] =
  ## What was selected on the pages of the tour.
  let folder = newFolder()
  let selected = new seq[int]
  let pages = new seq[ShownPage]
  let controller = new Controller
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (newGameClicks.toDeque, newGameNames.toDeque)
    clicker.skipsNews = true
    clicker.decide = proc (clicker: Clicker) =
      if selected[].len == 0 and not clicker.isAtMenu: clicker.click(doneTarget)
      elif selected[].len == tour.len: clicker.leave
      else:
        var screen = Screen(page: clicker.exchange.readPage)
        for event in controller[].rest(screen): screen.mouse = event.mouse
        pages[].add screen.page
        selected[].add controller[].findSelected(screen).get.number
        let target = tour[selected[].high][1]
        # The pointer goes there before the click.
        (screen.mouse.x, screen.mouse.y) = screen.page.controls.find(target).get.middle
        discard controller[].rest(screen)
        clicker.click(target)
  discard folder.playWith(newAutosave(folder / "autosave"), Random(state: 1997), prepare,
                          gameFolder = inventedFolder)
  (selected[], pages[])

proc press(page: ShownPage; start: Control; button: Command): Control =
  ## Where a direction leads to from something on a page.
  var (controller, screen) = (Controller(), Screen(page: page))
  (screen.mouse.x, screen.mouse.y) = start.middle
  for event in controller.press(screen, button): screen.mouse = event.mouse
  controller.findSelected(screen).get

suite "what a controller selects":
  let (selected, pages) = followTour()

  test "is at first a choice, a number in a squad or Done, and on the way back what it was":
    var expected: seq[int]
    for (number, _) in tour: expected.add number
    check selected == expected

  test "goes round along the buttons above and below a squad, and not to the players":
    let squad = pages[2]
    for number in [topicButton, tablesButton]:
      let buttons = squad.controls.filterIt(it.y == squad.controls.find(ord(number)).get.y)
      check buttons.len >= 4
      for i, button in buttons:
        check squad.press(button, rightCommand) == buttons[(i + 1) mod buttons.len]
        check squad.press(button, leftCommand) == buttons[(i + buttons.high) mod buttons.len]

  test "can go forward and back on the button for the topic of a squad, and on no other there":
    check pages[2].controls.filterIt(it.hasTwoWays).mapIt(it.number) == [ord(topicButton)]

  test "stays in the row of a squad for who goes to the left or right":
    let squad = pages[2]
    let boxes = squad.controls.filterIt(it.number in shirtBoxTarget ..< nameTarget)
    let names = squad.controls.filterIt(it.number in nameTarget ..< shirtTarget)
    let rows = (names.len + 1) div 2 # in the left half of the list
    for i in rows ..< names.len: # the right half
      check squad.press(names[i], rightCommand) != names[i] # the numbers beside the list
      check squad.press(names[i], leftCommand) == boxes[i]
      check squad.press(boxes[i], leftCommand) == names[i - rows]
      check squad.press(names[i - rows], rightCommand) == boxes[i]
      check squad.press(names[i - rows], leftCommand) == boxes[i - rows]

# --- Turning pages ---
# Which buttons lead to the page before and after, for the shoulder buttons of a controller.

type
  Way = tuple[back, on: Option[int]] ## the numbers of the buttons, if there are any
  TurningDisplay = ref object of Display
    ## One where the last click came from a controller, if `way` says so.
    way: Option[Turning]

method turning(display: TurningDisplay): Option[Turning] = display.way

const
  (first, second) = (CompetitionId(0), CompetitionId(1))
  linesOfDivision = 20
  linesOfGroup = 4
  toClubInfo = [ord(squadsItem), 0, ord(generalButton)]

func findWay(page: Page): Way =
  func find(turning: Turning): Option[int] =
    let targets = page.targets.filterIt(turning in it.turnings)
    if targets.len == 0: none(int) else: some(targets[0].number)
  (find(toPreviousPage), find(toNextPage))

func way(back, on: int): Way = (some(back), some(on))

proc turnThroughClubInfo(): seq[int] =
  ## What somebody clicks who turns the pages about a club until the first one is back.
  let folder = newFolder()
  let turned = new seq[int]
  var hasBegun = false
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (newGameClicks.toDeque, newGameNames.toDeque)
    clicker.skipsNews = true
    clicker.decide = proc (clicker: Clicker) =
      let next = clicker.exchange.readControls.filterIt(toNextPage in it.turnings)
      if not hasBegun and not clicker.isAtMenu: clicker.click(doneTarget)
      elif not hasBegun:
        hasBegun = true
        clicker.numbers = toClubInfo[1 .. ^1].toDeque
        clicker.click(toClubInfo[0])
      elif turned[].len > ord(high(InfoTopic)): clicker.leave
      else:
        turned[].add next[0].number
        clicker.click(next[0].number)
  discard folder.playWith(newAutosave(folder / "autosave"), Random(state: 1997), prepare,
                          gameFolder = inventedFolder)
  turned[]

suite "the way through the pages of a screen":
  let lettering = readGameFonts().measure

  test "goes from the top of a table to its bottom, and then to the next table":
    var game = Game()
    for name in ["One", "Two"]: game.competitions.add Competition(name: name)
    game.clubs.add Club(longName: "Town")
    func list(count: int): seq[TablePart] =
      result = @[TablePart(competition: first, count: min(count, mostLines),
                           isWhole: count <= mostLines)]
      if count > mostLines:
        result.add TablePart(competition: first, first: count - mostLines, count: mostLines)
      result.add TablePart(competition: second, count: linesOfGroup, isWhole: true)
    proc ways(count: int): seq[Way] =
      result = @[]
      let parts = list(count)
      let table = LeagueTable(lines: newSeq[Standing](count))
      for shown in 0 .. parts.high:
        result.add tablePage(lettering, game, parts, shown, table, overall).findWay
    check ways(linesOfDivision) == [way(previousTableTarget, otherPartTarget),
                                    way(otherPartTarget, nextTableTarget),
                                    way(previousTableTarget, nextTableTarget)]
    check ways(linesOfGroup)[0] == way(previousTableTarget, nextTableTarget)

  test "goes through the list of teams, which has a button for each page":
    var game = Game()
    for number in 1 .. 2 * teamsPerPage + 1:
      game.clubs.add Club(englishShortName: "Town " & $number)
    let teams = toSeq(game.clubs.ids)
    proc way(shown: int): Way =
      teamChoicePage(lettering, game, TeamRequest(kind: humanTeams), teams, shown).findWay
    check way(1) == way(firstPageTarget + 2, firstPageTarget + 1)
    check way(2) == (some(firstPageTarget), some(firstPageTarget + 2))
    check way(3) == way(firstPageTarget + 1, firstPageTarget)

  test "goes through the kinds of teams, and through the parts of the list to the side":
    var game = Game()
    for number in 1 .. 2 * teamsPerPage: game.clubs.add Club(englishShortName: "Town " & $number)
    let teams = toSeq(game.clubs.ids)
    let page = teamChoicePage(lettering, game, TeamRequest(kind: representedTeams), teams, 1)
    check page.findWay == way(firstKindTarget + ord(nonLeagueTeams) - ord(representedTeams),
                              firstKindTarget + 1)
    let aside = page.targets.filterIt(it.sideways != {})
    check aside.mapIt(it.number) == [firstPageTarget + 1]
    check aside[0].sideways == {toPreviousPage, toNextPage} # as there are only two

  test "leaves the same team of the list selected, or the last one of a shorter page":
    const (teamsOnLast, chosen) = (18, teamsPerPage - 5) # in the third column, and the last has two
    var game = Game()
    for number in 1 .. teamsPerPage + teamsOnLast:
      game.clubs.add Club(englishShortName: "Town " & $number)
    let teams = toSeq(game.clubs.ids)
    var (controller, screen) = (Controller(), Screen())
    proc show(shown: int): int =
      ## The number of what is selected.
      let page = teamChoicePage(lettering, game, TeamRequest(kind: humanTeams), teams, shown)
      var clickables = Clickables()
      for target in page.targets: clickables.add target
      screen.page = ShownPage(number: screen.page.number + 1, opening: page.findOpening,
                              controls: clickables.listControls(OpenPages.default))
      for event in controller.rest(screen): screen.mouse = event.mouse
      controller.findSelected(screen).get.number
    check show(1) == 0 # the first team, and not `Done`
    let row = screen.page.controls.filterIt(it.number == chosen)[0].middle
    (screen.mouse.x, screen.mouse.y) = (row.x, row.y)
    for (command, shown, selected) in [(nextPageCommand, 2, teamsOnLast - 1),
                                       (previousPageCommand, 1, chosen)]:
      for event in controller.press(screen, command): screen.mouse = event.mouse
      check show(shown) == selected

  test "goes through the credits":
    check creditsPage(lettering, Game(), "", 1).findWay == way(credits.nextTarget,
        credits.nextTarget)
    check creditsPage(lettering, Game(), "", 2).findWay == way(backTarget, credits.nextTarget)

  test "goes through the parts of the page of a player, and through all pages of his career":
    var game = Game(today: some(Date(year: 1997, month: 7, day: 1)))
    game.clubs.add Club(englishShortName: "Town")
    let town = ClubId(0)
    game.players.add games.Player(secondName: "Lovelace", club: some(town), nation: some(town),
                                    born: Date(year: 1970, month: 1, day: 1))
    let career = repeat(CareerSeason(year: 1996, club: some(town)), 13) # on two pages
    proc way(topic: PlayerTopic; shown = 1): Way =
      playerPage(lettering, game, PlayerView(player: PlayerId(0), topic: topic,
                                             career: CareerView(career: career,
                                                 shown: shown))).findWay
    check way(skillsTopic) == way(ord(careerTopic), ord(conditionTopic))
    check way(PlayerTopic.transferTopic) == way(ord(contractTopic), ord(careerTopic))
    check way(careerTopic) == way(ord(PlayerTopic.transferTopic), player.nextTarget)
    check way(careerTopic, shown = 2) == way(player.previousTarget, ord(skillsTopic))

  test "goes through what there is to know about a club, in a game that is played":
    check turnThroughClubInfo() == toSeq(1 .. ord(high(InfoTopic))) & 0

  test "goes around with a controller, but stops at the ends with the buttons of the page":
    let display = TurningDisplay()
    proc turned(shown, step: int): int = display.turnPage(shown, count = 3, step)
    check [turned(1, -1), turned(1, 1), turned(3, 1)] == [1, 2, 3]
    display.way = some(toNextPage)
    check [turned(1, -1), turned(1, 1), turned(3, 1)] == [3, 2, 1]
    check display.turnPage(1, count = 1, step = 1) == 1
    check display.turnPage(1, count = 0, step = 1) == 1
