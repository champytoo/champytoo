## Play the original with nothing but a game controller.

import std/options
import app/[controller, keyboard, navigation, player_action]
import host/[computer, input, text_field]
import ui/controls
import player, states, suites

type Gamepad = ref object
  ## Somebody with a controller in their hands.
  player: Player
  controller: Controller
  mouse: MouseState
  typing: Typing

const mostSteps = 12 ## more than it takes to get from any control to another

proc newGamepad(player: Player): Gamepad =
  let gamepad = Gamepad(player: player, mouse: MouseState(x: 320, y: 240))
  let act = player.computer.onRequest
  player.computer.onRequest = proc (computer: Computer) =
    {.cast(gcsafe).}: gamepad.typing = computer.readTyping # the test waits meanwhile
    act(computer)
  gamepad

proc screen(gamepad: Gamepad): Screen =
  Screen(controls: gamepad.player.controls, mouse: gamepad.mouse, typing: gamepad.typing)

proc act(gamepad: Gamepad; actions: seq[PlayerAction]) =
  for action in actions:
    if action.kind == mouseAction:
      gamepad.mouse = action.mouse
      gamepad.player.moveMouse(action.mouse)
    elif action.kind == keyAction: gamepad.player.computer.input.pressKey(action.code)
  gamepad.player.wait

proc hold(gamepad: Gamepad; button: GamepadButton) =
  gamepad.act(gamepad.controller.press(gamepad.screen, button))

proc letGo(gamepad: Gamepad; button: GamepadButton) =
  gamepad.act(gamepad.controller.release(gamepad.screen, button))

proc tap(gamepad: Gamepad; buttons: varargs[GamepadButton]) =
  for button in buttons:
    gamepad.hold(button)
    gamepad.letGo(button)

proc isOn(gamepad: Gamepad; number: int): bool =
  for control in gamepad.player.controls:
    if control.number == number:
      return gamepad.mouse.x in control.x ..< control.x + control.width and
        gamepad.mouse.y in control.y ..< control.y + control.height
  false

proc walk(gamepad: Gamepad; number: int; directions: varargs[GamepadButton]) =
  ## Take steps in these directions, again and again, until the pointer is on a control.
  for _ in 1 .. mostSteps:
    for direction in directions:
      if gamepad.isOn(number): return
      gamepad.tap(direction)
  checkpoint("cannot get to control " & $number)
  fail()

proc pictureWithoutPointer(player: Player): uint32 =
  player.moveMouse(MouseState(x: 0, y: 0))
  player.wait
  player.pictureChecksum

suite "a game controller":
  test "leaves the logos, which have no control":
    let gamepad = newGamepad(newPlayer())
    gamepad.player.wait
    check gamepad.player.controls.len == 0
    gamepad.tap(padB)
    check gamepad.player.has(doneControl)

  test "chooses a club and types a name":
    let gamepad = newGamepad(restore(created))
    gamepad.player.wait
    check not gamepad.typing.isTyping
    gamepad.walk(0, padLeft, padUp)
    gamepad.tap(padA)
    gamepad.walk(1, padLeft, padDown)
    gamepad.tap(padA)
    check gamepad.typing.isTyping
    check gamepad.typing.lastLetter.isNone
    # What the last letter is after pressing these buttons.
    for (buttons, letter) in [(@[padUp], 'A'), (@[padRight, padUp, padUp], 'c'),
                              (@[padDown, padDown, padDown], '9'),
                              (@[padLeft, padDown, padUp], 'A')]:
      gamepad.tap(buttons)
      check gamepad.typing.lastLetter == some(letter)
    gamepad.tap(padA)
    check gamepad.typing.lastLetter.isNone # the second name
    gamepad.tap(padRight, padRight)
    check gamepad.typing.lastLetter == some('a')
    gamepad.tap(padLeft)
    check gamepad.typing.lastLetter == some('A')

  test "drags as a mouse does":
    let withMouse = restore(matchDay)
    let gamepad = newGamepad(restore(matchDay))
    gamepad.player.wait
    let before = gamepad.player.pictureWithoutPointer
    withMouse.wait
    withMouse.drag(firstShirtControl, 0)
    gamepad.walk(firstShirtControl, padRight, padUp)
    gamepad.hold(padA)
    gamepad.walk(0, padLeft, padUp)
    gamepad.letGo(padA)
    let after = gamepad.player.pictureWithoutPointer
    check after != before
    check after == withMouse.pictureWithoutPointer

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
