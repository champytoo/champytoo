## What a controller selects on the pages of a played game: first, and in the list of a squad.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils]
import app/[controller, exchange, player_event, visits]
import sim/random
import ui/[bars, controls, letters, main_menu, mouse, squad, start_menu]
import invented_files, own_games, own_leaders, suites
from folders import newFolder

const
  creation = [startTargets[newGameItem], 0, doneTarget, 1, 1, yesTarget, doneTarget]
  someMember = nameTarget + 3
  tour = [ ## what is selected on a page, and what is clicked there then
    (ord(goOnItem), ord(squadsItem)),
    (0, 0), # the first team
    (shirtBoxTarget, someMember),
    (doneTarget, doneTarget), # the page of the player
    (someMember, doneTarget),
    (0, doneTarget),
    (ord(goOnItem), ord(optionsItem)),
    (ord(saveItem), doneTarget),
    (ord(goOnItem), ord(squadsItem)),
    (0, 0),
    (shirtBoxTarget, doneTarget)]

proc followTour(): tuple[selected: seq[int], pages: seq[ShownPage]] =
  ## What was selected on the pages of the tour.
  let folder = newFolder()
  let selected = new seq[int]
  let pages = new seq[ShownPage]
  let controller = new Controller
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (creation.toDeque, ["", "Ada", "Lovelace"].toDeque)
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

  test "is at first Done in the main menu, the first of a list, and on the way back what it was":
    var expected: seq[int]
    for (number, _) in tour: expected.add number
    check selected == expected

  test "goes along the buttons above a squad, and not down to the players":
    let squad = pages[2]
    let buttons = squad.controls.filterIt(it.y == squad.controls.find(ord(topicButton)).get.y)
    check buttons.len >= 4
    for i, button in buttons:
      check squad.press(button, rightCommand) == buttons[min(i + 1, buttons.high)]
      check squad.press(button, leftCommand) == buttons[max(i - 1, 0)]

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
