## What a game controller does to the pointer and to a text, without a game.
##
## Needs nothing of the original.

import std/options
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
    check true.isPlayedWith(@[]) and true.isPlayedWith(@[toKey(enterKey)])
    check not true.isPlayedWith(@[mouse]) and not true.isPlayedWith(@[mouse, stick(0.1)])

  test "selects what a click would count for":
    let controls = @[Control(number: 1, x: 10, y: 10, width: 5, height: 5),
                     Control(number: 2, x: 0, y: 0, width: 50, height: 50)]
    check controls.findAt(12, 12) == some(controls[0])
    check controls.findAt(15, 12) == some(controls[1])
    check controls.findAt(50, 12).isNone
