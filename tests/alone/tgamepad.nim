## What a game controller does to the pointer and to a text, without a game.

import std/[options, sequtils]
import helpers/suites
import app/[clickables, controller, navigation, player_input, steering]
import sim/[clubs, games]
import sim/teams/lineups
import sim/transfers/search
import ui/[areas, controls, display, lettering, page, pictures, typing]
from ui/search as search_pages import findChange, skillLimitsPage
from ui/tactics import Tactics, placeTarget, playerTarget, tacticsPage

func follow(screen: var Screen; events: seq[PlayerEvent]) =
  ## Let the pointer go where a controller has moved it.
  for event in events: screen.mouse = event.mouse

suite "the buttons and the stick":
  test "moves the pointer with the stick, the faster the further and the longer it is pushed":
    func move(stick: StickPosition; seconds: float): MouseState =
      var controller: Controller
      var screen = Screen(mouse: MouseState())
      controller.moveStick(stick)
      for _ in 1 .. int(seconds * 120):
        screen.follow(controller.update(screen, 1 / 120))
      screen.mouse
    check move((0.1, 0.0), 1.0) == MouseState() # it trembles
    check move((0.25, 0.0), 1.0).x in 30 .. 60
    let halfway = move((0.55, 0.0), 1.0)
    check halfway.x in 200 .. 320 and halfway.y == 0
    let first = move((1.0, 0.0), 0.2).x
    check first in 140 .. 200
    check move((1.0, 0.0), 0.4).x > 2 * first + 40
    check move((1.0, 0.0), 0.7).x == pictureWidth - 1 # from one side to the other
    let slanting = move((0.7, 0.7), 0.2)
    check slanting.x == slanting.y and slanting.x < first

  test "shows the pointer only for the stick":
    var controller: Controller
    check not controller.needsPointer
    controller.moveStick((0.5, 0.0))
    check controller.needsPointer
    discard controller.press(Screen(), upCommand)
    check not controller.needsPointer

  test "goes on in a direction that is held":
    var controller: Controller
    var screen = Screen(typing: Typing(isTyping: true, lastLetter: some('b')))
    discard controller.press(screen, upCommand)
    check controller.update(screen, 0.3).len == 0
    check controller.update(screen, 0.1).len == 2 # one letter less, one more
    discard controller.release(screen, upCommand)
    check controller.update(screen, 1.0).len == 0

  test "does the same as the space bar and Enter for the speed of a match and Done":
    for isTyping in [false, true]: # where it adds a space
      var controller: Controller
      let screen = Screen(typing: Typing(isTyping: isTyping))
      check controller.press(screen, speedCommand).mapIt(it.code) == [' '.code]
      for (command, key) in [(fasterCommand, '+'), (slowerCommand, '-')]: # with a finger
        let keys = if isTyping: @[] else: @[key.code]
        check controller.press(screen, command).mapIt(it.code) == keys
      check controller.release(screen, speedCommand).len == 0
      check controller.press(screen, doneCommand).mapIt(it.code) == [enterKey.code]
      check controller.release(screen, doneCommand).len == 0

  test "goes one step back with B, and to the main menu with Start, which also accepts a text":
    for (command, isTyping, key) in [
        (backCommand, false, backKey), (backCommand, true, backKey),
        (mainMenuCommand, false, escapeKey), (mainMenuCommand, true, enterKey)]:
      var controller: Controller
      let screen = Screen(typing: Typing(isTyping: isTyping))
      check controller.press(screen, command).mapIt(it.code) == [key.code]
      check controller.release(screen, command).len == 0

  test "is known from the mouse, but not by a stick that trembles":
    let (button, mouse) = (actionCommand.begin, toMouse(MouseState()))
    func stick(x: float): PlayerEvent = PlayerEvent(kind: stickMoved, stick: (x, 0.0))
    func isUsedAfter(events: varargs[PlayerEvent]): bool =
      var use = DeviceUse()
      discard use.follow(@events, MouseState())
      use.isController
    check isUsedAfter(button) and isUsedAfter(stick(-0.5)) and not isUsedAfter(stick(0.1))
    check not isUsedAfter(screenshotCommand.begin)
    check isUsedAfter(button, toKey(enterKey))
    check not isUsedAfter(button, mouse) and not isUsedAfter(button, mouse, stick(0.1))

  test "is still used after another window, unless the mouse has clicked something":
    let (place, away) = (MouseState(x: 7, y: 8), PlayerEvent(kind: windowLeft))
    let moved = toMouse(MouseState(x: 300, y: 5))
    let clicked = toMouse(MouseState(x: 300, y: 5, buttons: {leftButton}))
    var use = DeviceUse()
    check use.follow(@[actionCommand.begin, moved, moved, away], place)[^1].mouse == place
    check use.isController
    check use.follow(@[away], place).len == 1 and use.isController
    check use.follow(@[moved, clicked, moved, away], place).len == 4 and not use.isController

  test "selects what a click would count for":
    let controls = @[Control(number: 1, x: 10, y: 10, width: 5, height: 5),
                     Control(number: 2, x: 0, y: 0, width: 50, height: 50)]
    check controls.findAt(12, 12) == some(controls[0])
    check controls.findAt(15, 12) == some(controls[1])
    check controls.findAt(50, 12).isNone

suite "the shoulder buttons and the triggers":
  const
    pointer = MouseState(x: 5, y: 5)
    counting = [previousPageCommand, nextPageCommand, topCommand, bottomCommand]
  let screen = Screen(mouse: pointer, page: ShownPage(controls: @[
    Control(number: 1, x: 0, y: 0, width: 20, height: 20),
    Control(number: 2, x: 100, y: 200, width: 50, height: 20, turnings: {toNextPage})]))

  test "click what turns the pages, and leave the pointer where it is":
    var controller = Controller()
    let events = controller.press(screen, nextPageCommand)
    check events.mapIt((it.mouse.x, it.mouse.y)) == [(125, 210), (125, 210), (125, 210), (5, 5)]
    check events.mapIt(it.mouse.buttons) == [{}, {nextPageButton}, {}, {}]
    check controller.release(screen, nextPageCommand).len == 0

  test "do nothing without such a button, while something is dragged or a text is typed":
    var controller = Controller()
    check controller.press(screen, previousPageCommand).len == 0
    var other = screen
    other.mouse.buttons = {leftButton}
    check controller.press(other, nextPageCommand).len == 0
    other = screen
    other.typing.isTyping = true
    check controller.press(other, nextPageCommand).len == 0

  test "hold - or + of two amounts, for who has selected any of these buttons":
    var controls = @[Control(number: 5, x: 0, y: 40, width: 10, height: 10)]
    for number in 1 .. 4:
      controls.add Control(number: number, x: 40 * number, y: 0, width: 10, height: 10,
                           counters: some([1, 2, 3, 4]))
    for selected in controls[1 .. ^1]:
      for i, command in counting:
        var controller = Controller()
        let (before, button) = (selected.middle, controls[i + 1].middle)
        var screen = Screen(mouse: MouseState(x: before.x, y: before.y),
                            page: ShownPage(controls: controls))
        screen.mouse = controller.press(screen, command)[^1].mouse
        check screen.mouse == MouseState(x: button.x, y: button.y, buttons: {leftButton})
        for other in counting: # The others do nothing in the meantime.
          if other == command: continue
          check controller.press(screen, other).len == 0
          check controller.release(screen, other).len == 0
        let events = controller.release(screen, command)
        check events.mapIt((it.mouse.x, it.mouse.y)) == [button, before]
        check events.allIt(it.mouse.buttons == {})
        check controller.release(screen, command).len == 0

  test "do what they always do beside these buttons":
    let controls = @[
      Control(number: 1, x: 0, y: 0, width: 20, height: 20, counters: some([1, 1, 1, 1])),
      Control(number: 2, x: 0, y: 40, width: 20, height: 20),
      Control(number: 3, x: 0, y: 80, width: 20, height: 20)]
    let screen = Screen(mouse: MouseState(x: 10, y: 50), page: ShownPage(controls: controls))
    for (command, y) in {topCommand: 10, bottomCommand: 90}:
      var controller = Controller()
      check controller.press(screen, command).mapIt(it.mouse) == @[MouseState(x: 10, y: y)]
      check controller.release(screen, command).len == 0

  test "do not take the player back to a page that they have left while they held - or +":
    var controller = Controller()
    var screen = Screen(mouse: pointer, page: ShownPage(number: 1, controls: @[
      Control(number: 1, x: 0, y: 0, width: 20, height: 20,
              counters: some([1, 2, 1, 2])),
      Control(number: 2, x: 40, y: 0, width: 20, height: 20)]))
    screen.mouse = controller.press(screen, nextPageCommand)[^1].mouse
    screen.page.number = 2
    check controller.release(screen, nextPageCommand).mapIt(it.mouse) == @[MouseState(x: 50, y: 10)]

  test "change each limit in a search for skills":
    var (game, clickables) = (Game(), Clickables())
    game.clubs.add Club(englishShortName: "Town")
    let page = skillLimitsPage(readGameFonts().measure, game, ClubId(0), anySkills())
    for target in page.targets: clickables.add target
    let controls = clickables.listControls(OpenPages.default)
    var changed = 0
    for control in controls:
      if control.counters.isNone: continue
      let skill = findChange(control.number).skill
      for (command, limit, step) in [(previousPageCommand, least, -1), (nextPageCommand, least, 1),
                                     (topCommand, most, -1), (bottomCommand, most, 1)]:
        var controller = Controller()
        let (x, y) = control.middle
        let mouse = controller.press(Screen(mouse: MouseState(x: x, y: y),
                                            page: ShownPage(controls: controls)), command)[^1].mouse
        let there = findChange(controls.findAt(mouse.x, mouse.y).get.number)
        check (there.skill, there.limit, there.step) == (skill, limit, step)
      inc changed
    check changed == 4 * searchedSkills.len

func restAt(controller: Controller; screen: Screen): seq[PlayerEvent] =
  ## What a controller does that forgets it at once.
  var forgetful = controller
  forgetful.rest(screen)

suite "what a controller has selected":
  let controls = @[Control(number: 1, x: 100, y: 100, width: 50, height: 20),
                   Control(number: 2, x: 100, y: 200, width: 50, height: 20)]
  proc at(x, y: int; buttons: set[MouseButton] = {}): Screen =
    Screen(page: ShownPage(controls: controls), mouse: MouseState(x: x, y: y, buttons: buttons))

  test "is what is nearest, if the pointer is on nothing":
    check Controller().findSelected(at(110, 105)) == some(controls[0])
    check Controller().findSelected(at(400, 160)) == some(controls[1])
    check Controller().findSelected(at(400, 159)) == some(controls[0])
    check Controller().findSelected(Screen()).isNone

  test "is where the pointer goes on a new page":
    let events = Controller().restAt(at(400, 300))
    check events.len == 1 and (events[0].mouse.x, events[0].mouse.y) == controls[1].middle
    check Controller().restAt(at(110, 105)).len == 0 # it stays where it was, if that is a control
    check Controller().restAt(Screen()).len == 0

  test "is only what the pointer is on for who moves that with the stick":
    var controller: Controller
    controller.moveStick((0.1, 0.0)) # it trembles
    check controller.rest(at(400, 300)).len == 1
    controller.moveStick((0.5, 0.0))
    controller.moveStick((0.0, 0.0))
    check controller.rest(at(400, 300)).len == 0
    check controller.findSelected(at(400, 300)).isNone
    check controller.findSelected(at(110, 105)) == some(controls[0])
    discard controller.press(at(400, 300), upCommand)
    check controller.rest(at(400, 300)).len == 1

  test "does not change while something is dragged":
    check Controller().restAt(at(400, 300, {leftButton})).len == 0

  test "is what A clicks":
    var controller: Controller
    let events = controller.press(at(400, 300), actionCommand)
    check events[^1].mouse.buttons == {leftButton}
    check (events[^1].mouse.x, events[^1].mouse.y) == controls[1].middle

  test "goes forward with A and back with X, if it has two ways":
    var (controller, both) = (Controller(), at(400, 300))
    both.page.controls[1].hasTwoWays = true
    for (command, isForward) in [(actionCommand, true), (alternateCommand, false)]:
      let events = controller.press(both, command)
      let clicks = events.filterIt(it.mouse.buttons != {})
      check clicks.len == 1 and clicks[0].mouse.buttons == {leftButton}
      let area = area(controls[1].x, controls[1].y, controls[1].width, controls[1].height)
      check area.isOnLeft(clicks[0].mouse.x) != isForward
      check (events[^1].mouse.x, events[^1].mouse.y) == controls[1].middle
      check controller.release(both, command).allIt(it.mouse.buttons == {})

  test "is nothing while a text is typed":
    var screen = at(400, 300)
    screen.typing.isTyping = true
    check Controller().findSelected(screen).isNone
    check Controller().restAt(screen).len == 0

  test "is a button of that page only for who points at it with the stick":
    let cancel = Control(number: 1, x: 480, y: 445, width: 150, height: 30)
    var screen = Screen(page: ShownPage(controls: @[cancel]), mouse: MouseState(x: 500, y: 450),
                        typing: Typing(isTyping: true))
    var controller = Controller()
    check controller.press(screen, actionCommand).mapIt(it.kind) == [keyEvent] # accepts the text
    check controller.press(screen, alternateCommand).len == 0
    controller.moveStick((0.5, 0.0))
    check controller.findSelected(screen) == some(cancel)
    check controller.press(screen, actionCommand)[^1].mouse.buttons == {leftButton}
    discard controller.press(screen, upCommand) # types again
    check controller.findSelected(screen).isNone

suite "a front menu":
  # Two items, of which the second is guarded.
  const (first, second) = (Control(number: 1, x: 0, y: 0, width: 50, height: 50),
                           Control(number: 2, x: 100, y: 0, width: 50, height: 50))

  func menu(selected: Control; isHome = true): Screen =
    let (x, y) = selected.middle
    let opening = Opening(isHome: isHome, guarded: some(second.number))
    Screen(page: ShownPage(controls: @[first, second], opening: opening),
           mouse: MouseState(x: x, y: y))

  test "has its selected item pressed by Done, but not a guarded one":
    var controller = Controller()
    let events = controller.press(menu(first), doneCommand)
    check events.mapIt(it.kind) == [mouseEvent, mouseEvent, mouseEvent]
    check events.mapIt(it.mouse.buttons) == [{}, {leftButton}, {}]
    check (events[^1].mouse.x, events[^1].mouse.y) == first.middle
    check controller.press(menu(second), doneCommand).len == 0
    check controller.press(menu(second), actionCommand).len > 0 # A still does

  test "is the only page where Done is not the Enter key":
    var controller = Controller()
    check controller.press(menu(first, isHome = false), doneCommand).mapIt(it.code) ==
      [enterKey.code]
    controller.moveStick((0.5, 0.0)) # who points has not selected anything
    check controller.press(menu(first), doneCommand).mapIt(it.code) == [enterKey.code]

suite "a name":
  test "is typed with the directions":
    var (controller, name) = (Controller(), "")
    proc press(command: Command): seq[PlayerEvent] =
      let last = if name == "": none(char) else: some(name[^1])
      controller.press(Screen(typing: Typing(isTyping: true, lastLetter: last)), command)
    for (commands, typed) in [
        (@[upCommand], "A"),
        (@[rightCommand, upCommand, upCommand], "Ac"),
        (@[downCommand, downCommand, downCommand], "A9"),
        (@[leftCommand, downCommand, upCommand], "A"),
        (@[rightCommand, rightCommand], "Aaa")]:
      for command in commands:
        for event in press(command):
          if event.code == backspaceKey.code: name.setLen(name.len - 1)
          else: name.add event.code.character
      check name == typed
    check press(actionCommand).mapIt(it.code) == [enterKey.code]

suite "a path":
  test "can have more signs than a name, and capitals beside small letters":
    func change(letter: char; takesPath: bool; command: Command): string =
      var controller = Controller()
      let screen = Screen(typing: Typing(isTyping: true, lastLetter: some(letter)),
                          page: ShownPage(opening: Opening(takesPath: takesPath)))
      result = ""
      for event in controller.press(screen, command):
        if event.code != backspaceKey.code: result.add event.code.character
    check change('a', takesPath = true, downCommand) == "/"
    check change('a', takesPath = false, downCommand) == "9"
    check change('z', takesPath = true, upCommand) == "A"
    var (letter, seen) = ('a', "")
    for _ in 1 .. 80:
      letter = change(letter, takesPath = true, upCommand)[0]
      seen.add letter
    for sign in "/\\~_:.": check sign in seen

suite "where a controller begins on a new page":
  # A list of three, and the button to leave.
  let controls = @[Control(number: 1, x: 0, y: 100, width: 90, height: 20),
                   Control(number: 2, x: 0, y: 120, width: 90, height: 20),
                   Control(number: 3, x: 0, y: 140, width: 90, height: 20),
                   Control(number: 99, x: 0, y: 440, width: 600, height: 30)]

  type Player = object
    ## Somebody who sees one page after the other.
    controller: Controller
    screen: Screen

  proc see(player: var Player; name: string; start = none(int); isHome = false; isUsed = true) =
    inc player.screen.page.number
    player.screen.page.controls = controls
    player.screen.page.opening = Opening(screen: name, start: start, isHome: isHome)
    player.screen.follow(player.controller.rest(player.screen, isUsed))

  proc press(player: var Player; button: Command) =
    player.screen.follow(player.controller.press(player.screen, button))
    player.screen.follow(player.controller.release(player.screen, button))
    discard player.controller.rest(player.screen)

  func selected(player: Player): int =
    player.controller.findSelected(player.screen).get(Control()).number

  test "is what the page says, or else Done":
    var player: Player
    player.see("menu", start = some(2))
    check player.selected == 2
    player.see("message")
    check player.selected == 99
    player.see("list", start = some(7)) # which cannot be clicked now
    check player.selected == 99

  test "is so at once, also while A is still down from the page before":
    var player: Player
    player.see("list", some(1))
    player.screen.follow(player.controller.press(player.screen, actionCommand))
    player.see("question", some(2))
    check player.selected == 2
    check player.screen.mouse.buttons == {leftButton} # until A comes up
    player.screen.mouse.y = 300 # now it is dragged
    check player.controller.rest(player.screen).len == 0

  test "is where the player is already, if it is the same screen":
    var player: Player
    player.see("list", some(1))
    player.press(downCommand)
    player.see("list", some(1))
    check player.selected == 2

  test "is where the player was, when they come back":
    var player: Player
    player.see("squad", some(1))
    player.press(downCommand)
    player.press(downCommand)
    player.see("somebody")
    player.see("", some(1)) # a message
    check player.selected == 1
    player.see("squad", some(1))
    check player.selected == 3

  test "is the first entry again after the main menu, but there it is where the player was":
    var player: Player
    for expected in [99, 3, 2]:
      player.see("Monday", some(99), isHome = true)
      check player.selected == expected
      player.press(upCommand)
      player.see("squad", some(1))
      check player.selected == 1
      player.press(downCommand)

  test "is what the main menu says on a new day":
    var player: Player
    for day in ["Monday", "Tuesday", "Monday"]:
      player.see(day, some(99), isHome = true)
      check player.selected == 99
      player.press(upCommand)

  test "does not matter to who uses the stick or the mouse":
    var player: Player
    player.see("list", some(1), isUsed = false)
    check player.screen.mouse == MouseState()
    player.controller.moveStick((0.5, 0.0))
    player.controller.moveStick((0.0, 0.0))
    player.see("other", some(1))
    check player.screen.mouse == MouseState()

# --- Pitch ---
# Dragging a player to another place on the page of the tactics.

type Pitch = object
  clickables: Clickables
  open: OpenPages
  controller: Controller
  screen: Screen

proc newPitch(): Pitch =
  ## The page of a team that plays 4-4-2.
  var game = Game()
  game.clubs.add Club(englishShortName: "Town")
  var tactics = Tactics(isOurs: true, lineup: Lineup(club: game.clubs[ClubId(0)],
                                                     shirtsInUse: lineupSize))
  tactics.lineup.club.takeFormation(usualFormation)
  for number in 1 .. lineupSize:
    game.players.add games.Player(secondName: "Lovelace")
    tactics.lineup.club.shirts[number].wearer = some(PlayerId(number - 1))
  result = Pitch()
  for target in tacticsPage(readGameFonts().measure, game, tactics).targets:
    result.clickables.add target

proc look(pitch: var Pitch) =
  pitch.screen.page = ShownPage(number: 1, controls: pitch.clickables.listControls(pitch.open))

proc press(pitch: var Pitch; command: Command) =
  pitch.screen.follow(pitch.controller.press(pitch.screen, command))

proc pickUp(pitch: var Pitch; shirt: int) =
  ## Take hold of a player, a little beside his middle.
  pitch.look
  let player = pitch.screen.page.controls.find(playerTarget + shirt - 1).get.middle
  pitch.screen.mouse = MouseState(x: player.x + 9, y: player.y)
  pitch.press(actionCommand)
  let places = placeTarget .. placeTarget + lastPlace
  pitch.clickables.beginDragging(DragRanges(
    stopped: playerTarget ..< playerTarget + shirtCount, woken: places, goals: toSeq(places)))
  pitch.look

proc place(pitch: Pitch): int =
  ## Where he is when he is dropped now.
  let mouse = pitch.screen.mouse
  pitch.clickables.findAt(mouse.x, mouse.y, pitch.open).get.number - placeTarget

suite "a player who is dragged over the pitch":
  const forward = 10 # beside the middle of the last line

  proc walk(commands: varargs[Command]): seq[int] =
    result = @[]
    var pitch = newPitch()
    pitch.pickUp(forward)
    result.add pitch.place
    for command in commands:
      pitch.press(command)
      result.add pitch.place

  test "goes to the players of the midfield, and between the two in its middle":
    check walk(downCommand, downCommand, rightCommand, rightCommand, rightCommand) ==
      [27, 22, 17, 18, 19, 20]

  test "stays on the pitch":
    check walk(leftCommand, leftCommand, upCommand) == [27, 26, 26, 26]
    check walk(rightCommand, rightCommand, rightCommand, rightCommand) == [27, 28, 29, 30, 30]
    let goalwards = walk(repeat(downCommand, 7))
    check goalwards[^3 .. ^1] == [2, goalPlace, goalPlace]

  test "lands where the players of the formation are shown":
    var pitch = newPitch()
    pitch.look
    let players = pitch.screen.page.controls
    pitch.pickUp(forward)
    for number, place in allFormations[usualFormation].places:
      if number > lineupSize: break
      let (player, goal) = (players.find(playerTarget + number - 1).get,
                            pitch.screen.page.controls.find(placeTarget + place).get)
      check goal.middle == player.middle
      check goal.landing == some(area(player.x, player.y, player.width, player.height))
      pitch.screen.mouse = MouseState(x: goal.middle.x, y: goal.middle.y)
      check pitch.place == place
