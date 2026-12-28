## What a controller selects first on the pages of a game that is played.
##
## Needs nothing of the original.

import std/[deques, options, os]
import app/[controller, exchange, player_action, visits]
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
    (nameTarget, someMember),
    (doneTarget, doneTarget), # the page of the player
    (someMember, doneTarget),
    (0, doneTarget),
    (ord(goOnItem), ord(optionsItem)),
    (ord(saveItem), doneTarget),
    (ord(goOnItem), ord(squadsItem)),
    (0, 0),
    (nameTarget, doneTarget)]

proc followTour(): seq[int] =
  ## What was selected on the pages of the tour.
  let folder = newFolder()
  let selected = new seq[int]
  let controller = new Controller
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (creation.toDeque, ["", "Ada", "Lovelace"].toDeque)
    clicker.skipsNews = true
    clicker.decide = proc (clicker: Clicker) =
      if selected[].len == 0 and not clicker.isAtMenu: clicker.click(doneTarget)
      elif selected[].len == tour.len: clicker.leave
      else:
        var screen = Screen(page: clicker.exchange.readPage)
        for action in controller[].rest(screen): screen.mouse = action.mouse
        selected[].add controller[].findSelected(screen).get.number
        let target = tour[selected[].high][1]
        # The pointer goes there before the click.
        (screen.mouse.x, screen.mouse.y) = screen.page.controls.find(target).get.middle
        discard controller[].rest(screen)
        clicker.click(target)
  discard folder.playWith(newAutosave(folder / "autosave"), Random(state: 1997), prepare,
                          gameFolder = inventedFolder)
  selected[]

suite "what a controller selects first":
  test "is Done in the main menu, the first of a list, and what was selected on the way back":
    var expected: seq[int]
    for (selected, _) in tour: expected.add selected
    check followTour() == expected
