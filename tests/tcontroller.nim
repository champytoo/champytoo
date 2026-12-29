## Play the original with nothing but a game controller.

import std/options
import app/controller except doneControl
import app/player_input
import host/[computer, input, text_field]
import ui/controls
import pairs, player, states, suites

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
  Screen(page: ShownPage(controls: gamepad.player.controls), mouse: gamepad.mouse,
         typing: gamepad.typing)

proc act(gamepad: Gamepad; events: seq[PlayerEvent]) =
  for event in events:
    if event.kind == mouseEvent:
      gamepad.mouse = event.mouse
      gamepad.player.moveMouse(event.mouse)
    elif event.kind == keyEvent: gamepad.player.computer.input.pressKey(event.code.toBios)
  gamepad.player.wait

proc hold(gamepad: Gamepad; button: Command) =
  gamepad.act(gamepad.controller.press(gamepad.screen, button))

proc letGo(gamepad: Gamepad; button: Command) =
  gamepad.act(gamepad.controller.release(gamepad.screen, button))

proc tap(gamepad: Gamepad; buttons: varargs[Command]) =
  for button in buttons:
    gamepad.hold(button)
    gamepad.letGo(button)

proc isOn(gamepad: Gamepad; number: int): bool =
  for control in gamepad.player.controls:
    if control.number == number:
      return gamepad.mouse.x in control.x ..< control.x + control.width and
        gamepad.mouse.y in control.y ..< control.y + control.height
  false

proc walk(gamepad: Gamepad; number: int; directions: varargs[Command]) =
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
  test "leaves the logos of the original, which have no control":
    let gamepad = newGamepad(newPlayer(originalOnly))
    gamepad.player.wait
    check gamepad.player.controls.len == 0
    gamepad.tap(backCommand)
    check gamepad.player.has(doneControl)

  test "chooses a club and types a name":
    let gamepad = newGamepad(restore(created))
    gamepad.player.wait
    check not gamepad.typing.isTyping
    gamepad.walk(0, leftCommand, upCommand)
    gamepad.tap(actionCommand)
    gamepad.walk(1, leftCommand, downCommand)
    gamepad.tap(actionCommand)
    check gamepad.typing.isTyping
    check gamepad.typing.lastLetter.isNone
    # What the last letter is after pressing these buttons.
    for (buttons, letter) in [(@[upCommand], 'A'), (@[rightCommand, upCommand, upCommand], 'c'),
                              (@[downCommand, downCommand, downCommand], '9'),
                              (@[leftCommand, downCommand, upCommand], 'A')]:
      gamepad.tap(buttons)
      check gamepad.typing.lastLetter == some(letter)
    gamepad.tap(actionCommand)
    check gamepad.typing.lastLetter.isNone # the second name
    gamepad.tap(rightCommand, rightCommand)
    check gamepad.typing.lastLetter == some('a')
    gamepad.tap(leftCommand)
    check gamepad.typing.lastLetter == some('A')

  test "drags as a mouse does":
    let withMouse = restore(matchDay)
    let gamepad = newGamepad(restore(matchDay))
    gamepad.player.wait
    let before = gamepad.player.pictureWithoutPointer
    withMouse.wait
    withMouse.drag(firstShirtControl, 0)
    gamepad.walk(firstShirtControl, rightCommand, upCommand)
    gamepad.hold(actionCommand)
    gamepad.walk(0, leftCommand, upCommand)
    gamepad.letGo(actionCommand)
    let after = gamepad.player.pictureWithoutPointer
    check after != before
    check after == withMouse.pictureWithoutPointer
