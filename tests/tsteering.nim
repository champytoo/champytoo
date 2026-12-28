## Playing with the keyboard alone.
##
## Needs nothing of the original.

import std/[options, sequtils]
import app/[controller, keyboard, player_action, steering]
import ui/[controls, mouse]
import suites

const
  pressKinds = {gamepadPressed, gamepadReleased}
  directions = [(leftSteers, padLeft), (rightSteers, padRight), (upSteers, padUp),
                (downSteers, padDown)]
  others = [(pageUpSteers, padL1), (pageDownSteers, padR1), (homeSteers, padL2), (endSteers, padR2),
            (backspaceSteers, padX), (deleteSteers, padB)]

func press(key: SteeringKey; isRepeated = false): PlayerAction =
  PlayerAction(kind: steeringPressed, key: key, isRepeated: isRepeated)

func release(key: SteeringKey): PlayerAction = PlayerAction(kind: steeringReleased, key: key)

func steer(action: PlayerAction; isTyping = false; hasSelected = false): seq[PlayerAction] =
  ## What an action means when no key is held.
  var steering = Steering()
  steering.steer(action, isTyping, hasSelected)

func codes(actions: seq[PlayerAction]): seq[uint16] = actions.mapIt(it.code)

suite "the keys that stand for a controller":
  test "are its buttons, as long as they are held":
    for (key, button) in @directions & @others:
      var steering = Steering()
      let actions = [press(key), press(key, isRepeated = true), release(key)].mapIt(
        steering.steer(it, isTyping = false, hasSelected = false))
      check actions.mapIt(it.len) == [1, 0, 1]
      check actions[0][0].kind == gamepadPressed and actions[0][0].button == button
      check actions[2][0].kind == gamepadReleased and actions[2][0].button == button

  test "are Enter for the left mouse button, but for Done when the mouse is used":
    check press(enterSteers).steer.codes == [uint16(enterKey)]
    check release(enterSteers).steer.len == 0
    let actions = press(enterSteers).steer(hasSelected = true)
    check actions.mapIt(it.button) == [padA]

  test "leave a text alone, but for Enter and Backspace":
    for (key, _) in @directions & @others:
      if key != backspaceSteers: check press(key).steer(isTyping = true).len == 0
    for isRepeated in [false, true]:
      check press(backspaceSteers, isRepeated).steer(isTyping = true).codes ==
        [uint16(backspaceKey)]
    check press(enterSteers).steer(isTyping = true, hasSelected = true).codes == [uint16(enterKey)]

  test "are let go also when a text is typed by then":
    var steering = Steering()
    discard steering.steer(press(enterSteers), isTyping = false, hasSelected = true)
    let actions = steering.steer(release(enterSteers), isTyping = true, hasSelected = true)
    check actions.mapIt(it.kind) == [gamepadReleased]

  test "do not change what is done otherwise":
    let actions = [toKey(uint16('a')), toMouse(MouseState(x: 3, y: 4))]
    for action in actions: check action.steer.mapIt(it.kind) == [action.kind]

  test "select something and click it":
    let controls = @[Control(number: 1, x: 0, y: 0, width: 20, height: 20),
                     Control(number: 2, x: 100, y: 0, width: 20, height: 20)]
    var screen = Screen(page: ShownPage(controls: controls), mouse: MouseState(x: 5, y: 5))
    var (steering, controller, isUsed) = (Steering(), Controller(), false)
    var clicked: seq[Option[Control]] = @[]
    for key in [rightSteers, enterSteers]:
      for action in [press(key), release(key)]:
        for meant in steering.steer(action, isTyping = false, isUsed):
          isUsed = isUsed.isPlayedWith(@[meant])
          check meant.kind in pressKinds
          let done = if meant.kind == gamepadPressed: controller.press(screen, meant.button)
                     else: controller.release(screen, meant.button)
          for step in done:
            screen.mouse = step.mouse
            if leftButton in screen.mouse.buttons: clicked.add controller.findSelected(screen)
    check clicked == [some(controls[1])]
    check screen.mouse.buttons == {}
