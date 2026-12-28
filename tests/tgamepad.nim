## What a game controller does to the pointer and to a text, without a game.
##
## Needs nothing of the original.

import std/[options, sequtils]
import app/[controller, keyboard, navigation, player_action]
import ui/[controls, mouse, typing]
import suites

suite "the buttons and the stick":
  test "moves the pointer with the stick, however little it is pushed":
    var controller: Controller
    var screen = Screen(mouse: MouseState(x: 320, y: 240))
    controller.moveStick((0.25, 0.0))
    for _ in 1 .. 120: # one second
      for action in controller.update(screen, 1 / 120): screen.mouse = action.mouse
    check screen.mouse.x in 350 .. 352
    check screen.mouse.y == 240

  test "goes on in a direction that is held":
    var controller: Controller
    var screen = Screen(typing: Typing(isTyping: true, lastLetter: some('b')))
    discard controller.press(screen, padUp)
    check controller.update(screen, 0.3).len == 0
    check controller.update(screen, 0.1).len == 2 # one letter less, one more
    discard controller.release(screen, padUp)
    check controller.update(screen, 1.0).len == 0

  test "is known from the mouse, but not by a stick that trembles":
    let (button, mouse) = (PlayerAction(kind: gamepadPressed, button: padUp), toMouse(MouseState()))
    func stick(x: float): PlayerAction = PlayerAction(kind: stickMoved, stick: (x, 0.0))
    check false.isPlayedWith(@[button]) and false.isPlayedWith(@[stick(-0.5)])
    check not false.isPlayedWith(@[stick(0.1)])
    check false.isPlayedWith(@[PlayerAction(kind: gamepadPressed, button: padA)])
    check true.isPlayedWith(@[]) and true.isPlayedWith(@[toKey(enterKey)])
    check not true.isPlayedWith(@[mouse]) and not true.isPlayedWith(@[mouse, stick(0.1)])

  test "selects what a click would count for":
    let controls = @[Control(number: 1, x: 10, y: 10, width: 5, height: 5),
                     Control(number: 2, x: 0, y: 0, width: 50, height: 50)]
    check controls.findAt(12, 12) == some(controls[0])
    check controls.findAt(15, 12) == some(controls[1])
    check controls.findAt(50, 12).isNone

suite "the shoulder buttons":
  const pointer = MouseState(x: 5, y: 5)
  let screen = Screen(mouse: pointer, page: ShownPage(controls: @[
    Control(number: 1, x: 0, y: 0, width: 20, height: 20),
    Control(number: 2, x: 100, y: 200, width: 50, height: 20, turning: some(onward))]))

  test "click what turns the pages, and leave the pointer where it is":
    var controller = Controller()
    let actions = controller.press(screen, padR1)
    check actions.mapIt((it.mouse.x, it.mouse.y)) == [(125, 210), (125, 210), (125, 210), (5, 5)]
    check actions.mapIt(it.mouse.buttons) == [{}, {leftButton}, {}, {}]
    check controller.release(screen, padR1).len == 0

  test "do nothing without such a button, while something is dragged or a text is typed":
    var controller = Controller()
    check controller.press(screen, padL1).len == 0
    var other = screen
    other.mouse.buttons = {leftButton}
    check controller.press(other, padR1).len == 0
    other = screen
    other.typing.isTyping = true
    check controller.press(other, padR1).len == 0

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
    for i, turning in [backward, onward]:
      result.controls.add Control(number: pageButtons + i, x: 200 + 100 * i, y: 210, width: 100,
                                  height: 30, turning: some(turning))

  proc show(controller: var Controller; screen: var Screen; page: ShownPage): int =
    ## The number of what is selected when the page is there.
    screen.page = page
    for action in controller.rest(screen): screen.mouse = action.mouse
    controller.findSelected(screen).get.number

  proc push(controller: var Controller; screen: var Screen; button: GamepadButton) =
    for action in controller.press(screen, button): screen.mouse = action.mouse

  test "has the same row selected, or the last while there is no such row":
    var (controller, screen) = (Controller(), Screen())
    check controller.show(screen, page(1, listLength, listLength)) == leftList
    for button in [padRight, padDown, padDown, padDown]: controller.push(screen, button)
    controller.push(screen, padR1)
    check controller.show(screen, page(2, listLength, listLength)) == rightList + 3
    controller.push(screen, padR1)
    check controller.show(screen, page(3, listLength, 2)) == rightList + 1
    controller.push(screen, padR1)
    check controller.show(screen, page(4, 3, 0)) == leftList + 2
    controller.push(screen, padL1)
    check controller.show(screen, page(5, listLength, listLength)) == rightList + 3
    for button in [padL2, padR1]: controller.push(screen, button)
    check controller.show(screen, page(6, 3, 0)) == leftList + 2 # and not the nearest

  test "has the new row selected, if the player has gone to another":
    var (controller, screen) = (Controller(), Screen())
    discard controller.show(screen, page(1, listLength, listLength))
    for button in [padDown, padDown, padR1]: controller.push(screen, button)
    check controller.show(screen, page(2, 1, 0)) == leftList
    controller.push(screen, padR1)
    check controller.show(screen, page(3, listLength, 0)) == leftList + 2
    for button in [padUp, padL1]: controller.push(screen, button)
    check controller.show(screen, page(4, listLength, 0)) == leftList + 1

  test "has the same row selected if it has another name, but other new pages begin anew":
    var (controller, screen) = (Controller(), Screen())
    discard controller.show(screen, page(1, listLength, 0, "one table"))
    for button in [padDown, padR1]: controller.push(screen, button)
    check controller.show(screen, page(2, listLength, 0, "another table")) == leftList + 1
    controller.push(screen, padA)
    screen.mouse.buttons = {}
    check controller.show(screen, page(3, listLength, 0, "a team")) == leftList

suite "the triggers":
  func row(number, x, y: int; height = 20): Control =
    Control(number: number, x: x, y: y, width: 90, height: height)
  # Two columns with a row in the first that cannot be chosen, below a bar and above another.
  let screen = Screen(page: ShownPage(controls: @[
    row(1, 0, 10, height = 31), row(2, 0, 100), row(3, 0, 121, height = 21), row(4, 0, 163),
    row(5, 100, 100), row(6, 100, 121), row(9, 0, 400, height = 31)]))
  proc jump(x, y: int; button: GamepadButton): (int, int) =
    var (controller, screen) = (Controller(), screen)
    screen.mouse = MouseState(x: x, y: y)
    let mouse = controller.press(screen, button)[^1].mouse
    (mouse.x, mouse.y)

  test "go to the top and the bottom of the column that is selected":
    check jump(10, 130, padR2) == screen.page.controls[3].middle
    check jump(10, 170, padL2) == screen.page.controls[1].middle
    check jump(150, 105, padR2) == screen.page.controls[5].middle
    check jump(10, 105, padL2) == screen.page.controls[1].middle

  test "stay on what is in no list":
    for button in [padL2, padR2]: check jump(10, 15, button) == screen.page.controls[0].middle

func restAt(controller: Controller; screen: Screen): seq[PlayerAction] =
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
    let actions = Controller().restAt(at(400, 300))
    check actions.len == 1 and (actions[0].mouse.x, actions[0].mouse.y) == controls[1].middle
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
    discard controller.press(at(400, 300), padUp)
    check controller.rest(at(400, 300)).len == 1

  test "does not change while something is dragged":
    check Controller().restAt(at(400, 300, {leftButton})).len == 0

  test "is what A clicks":
    var controller: Controller
    let actions = controller.press(at(400, 300), padA)
    check actions[^1].mouse.buttons == {leftButton}
    check (actions[^1].mouse.x, actions[^1].mouse.y) == controls[1].middle

  test "is nothing while a text is typed":
    var screen = at(400, 300)
    screen.typing.isTyping = true
    check Controller().findSelected(screen).isNone
    check Controller().restAt(screen).len == 0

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
    for action in player.controller.rest(player.screen, isUsed): player.screen.mouse = action.mouse

  proc press(player: var Player; button: GamepadButton) =
    for action in player.controller.press(player.screen, button): player.screen.mouse = action.mouse
    for action in player.controller.release(player.screen, button):
      player.screen.mouse = action.mouse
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
    for action in player.controller.press(player.screen, padA): player.screen.mouse = action.mouse
    player.see("question", some(2))
    check player.selected == 2
    check player.screen.mouse.buttons == {leftButton} # until A comes up
    player.screen.mouse.y = 300 # now it is dragged
    check player.controller.rest(player.screen).len == 0

  test "is where the player is already, if it is the same screen":
    var player: Player
    player.see("list", some(1))
    player.press(padDown)
    player.see("list", some(1))
    check player.selected == 2

  test "is where the player was, when they come back":
    var player: Player
    player.see("squad", some(1))
    player.press(padDown)
    player.press(padDown)
    player.see("somebody")
    player.see("", some(1)) # a message
    check player.selected == 1
    player.see("squad", some(1))
    check player.selected == 3

  test "is the first entry again after the main menu, and always the same there":
    var player: Player
    for _ in 1 .. 2:
      player.see("menu", some(99), isHome = true)
      check player.selected == 99
      player.press(padUp)
      player.see("squad", some(1))
      check player.selected == 1
      player.press(padDown)

  test "does not matter to who uses the stick or the mouse":
    var player: Player
    player.see("list", some(1), isUsed = false)
    check player.screen.mouse == MouseState()
    player.controller.moveStick((0.5, 0.0))
    player.controller.moveStick((0.0, 0.0))
    player.see("other", some(1))
    check player.screen.mouse == MouseState()
