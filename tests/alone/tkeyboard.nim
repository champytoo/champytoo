## Playing with the keyboard, a finger or the wheel, and where going back leads.

import std/[math, options, os, sequtils, unicode]
import helpers/[invented_worlds, own_games, own_display, suites]
import app/[controller, exchange, navigation, photos, player_input, steering, window_display]
import io/game_files
import play/menus/start
import sim/random
import ui/[controls, display, lettering, menus, page, page_parts]
from helpers/folders import newFolder

# --- Keys ---

suite "the keyboard":
  test "ends the game with the star, but not while somebody types":
    let star = '*'.code
    check star.isQuitting(isTyping = false)
    check not star.isQuitting(isTyping = true)
    check star.toTypedKey.get.letter == "*"
    check not 'a'.code.isQuitting(isTyping = false)

  test "types the letters of all languages":
    for letter in "a~Öðłşяά".runes:
      check letter.isTypeable
      check letter.code.toTypedKey.get.letter == $letter
    for sign in ["\n", "\x7F", "\u0085"]: check not sign.runeAt(0).isTypeable

  test "has a character only for letters that a page may ask for":
    check 'c'.code.character == 'c'
    for key in [enterKey.code, "ö".runeAt(0).code]: check key.character == noCharacter
    for key in [escapeKey, backKey]: check key.code.character == backCharacter
    for key in [fasterKey, slowerKey]: check key.code.toTypedKey.isNone

# --- The keyboard alone ---

const
  pressKinds = {commandBegun, commandEnded}
  directions = [(leftSteers, leftCommand), (rightSteers, rightCommand), (upSteers, upCommand),
                (downSteers, downCommand)]
  others = [(pageUpSteers, previousPageCommand), (pageDownSteers, nextPageCommand),
            (homeSteers, topCommand), (endSteers, bottomCommand), (deleteSteers, backCommand),
            (backspaceSteers, alternateCommand)]

func press(key: SteeringKey; isRepeated = false): PlayerEvent =
  PlayerEvent(kind: steeringPressed, key: key, isRepeated: isRepeated)

func release(key: SteeringKey; isLost = false): PlayerEvent =
  PlayerEvent(kind: steeringReleased, key: key, isLost: isLost)

func steer(event: PlayerEvent; isTyping = false; hasSelected = false): seq[PlayerEvent] =
  ## What an event means when no key is held.
  var steering = Steering()
  steering.steer(event, isTyping, hasSelected)

func steerAll(events: openArray[PlayerEvent]; isTyping = false;
              hasSelected = true): seq[(PlayerEventKind, Command)] =
  ## What several keys mean one after the other.
  result = @[]
  var steering = Steering()
  for event in events:
    for meant in steering.steer(event, isTyping, hasSelected):
      result.add (meant.kind, meant.command)

func codes(events: seq[PlayerEvent]): seq[KeyCode] = events.mapIt(it.code)

suite "the keys that stand for a controller":
  test "are its buttons, as long as they are held":
    for (key, command) in @directions & @others:
      var steering = Steering()
      let events = [press(key), press(key, isRepeated = true), release(key)].mapIt(
        steering.steer(it, isTyping = false, hasSelected = false))
      check events.mapIt(it.len) == [1, 0, 1]
      check events[0][0].kind == commandBegun and events[0][0].command == command
      check events[2][0].kind == commandEnded and events[2][0].command == command

  test "are Ctrl and Alt for a click, when they are tapped alone after something was selected":
    for (key, command) in [(ctrlSteers, actionCommand), (altSteers, alternateCommand)]:
      check [press(key), release(key)].steerAll == [(commandBegun, command),
                                                    (commandEnded, command)]
      check [press(key), release(key)].steerAll(hasSelected = false).len == 0
      check [press(key), release(key)].steerAll(isTyping = true).len == 0
      check [press(key), release(key, isLost = true)].steerAll.len == 0 # as with Alt+Tab
    check [press(altSteers), press(homeSteers), release(homeSteers), release(altSteers)].steerAll ==
      [(commandBegun, topCommand), (commandEnded, topCommand)]
    check [press(shiftSteers), release(shiftSteers)].steerAll.len == 0
    var steering = Steering()
    for event in [press(altSteers), fullScreenCommand.begin, release(altSteers)]:
      check steering.steer(event, isTyping = false, hasSelected = true).allIt(
        it.command == fullScreenCommand)

  test "drag with the arrows as long as Ctrl or Shift is held":
    for key in [ctrlSteers, shiftSteers]:
      check [press(key), press(downSteers), release(downSteers), press(rightSteers),
             release(rightSteers), release(key)].steerAll ==
        [(commandBegun, actionCommand), (commandBegun, downCommand), (commandEnded, downCommand),
         (commandBegun, rightCommand), (commandEnded, rightCommand), (commandEnded, actionCommand)]

  test "leave a text alone, but for Backspace":
    for (key, _) in @directions & @others:
      if key != backspaceSteers: check press(key).steer(isTyping = true).len == 0
    for isRepeated in [false, true]:
      check press(backspaceSteers, isRepeated).steer(isTyping = true).codes ==
        [backspaceKey.code]

  test "hold a button that counts again and again with Ctrl":
    for (key, canRepeat, count) in [(ctrlSteers, true, 1), (ctrlSteers, false, 0),
                                    (altSteers, true, 0), (shiftSteers, true, 0)]:
      var steering = Steering()
      discard steering.steer(press(key), isTyping = false, hasSelected = true)
      check steering.update(0.1, canRepeat).len == 0
      let begun = steering.update(0.15, canRepeat)
      check begun.mapIt((it.kind, it.command)) == repeat((commandBegun, actionCommand), count)
      check steering.update(1.0, canRepeat).len == 0
      if count > 0:
        let ended = steering.steer(release(key), isTyping = false, hasSelected = true)
        check ended.mapIt((it.kind, it.command)) == [(commandEnded, actionCommand)]

  test "are let go also when a text is typed by then":
    var steering = Steering()
    discard steering.steer(press(backspaceSteers), isTyping = false, hasSelected = true)
    let events = steering.steer(release(backspaceSteers), isTyping = true, hasSelected = true)
    check events.mapIt(it.kind) == [commandEnded]

  test "are joined by Enter once something was selected, for the front menus":
    check [toKey(enterKey)].steerAll == [(commandBegun, doneCommand), (commandEnded, doneCommand)]
    check toKey(enterKey).steer(hasSelected = false).codes == [enterKey.code]
    check toKey(enterKey).steer(isTyping = true, hasSelected = true).codes == [enterKey.code]

  test "do not change what is done otherwise":
    let events = [toKey('a'), toMouse(MouseState(x: 3, y: 4))]
    for event in events: check event.steer.mapIt(it.kind) == [event.kind]

  test "select something and click it":
    let controls = @[Control(number: 1, area: area(0, 0, 20, 20)),
                     Control(number: 2, area: area(100, 0, 20, 20))]
    var screen = Screen(page: ShownPage(controls: controls), mouse: MouseState(x: 5, y: 5))
    var (steering, controller, use) = (Steering(), Controller(), DeviceUse())
    var clicked: seq[Option[Control]] = @[]
    for key in [rightSteers, ctrlSteers]:
      for event in [press(key), release(key)]:
        for meant in steering.steer(event, isTyping = false, use.isController):
          discard use.follow(@[meant], screen.mouse)
          check meant.kind in pressKinds
          let done = if meant.kind == commandBegun: controller.press(screen, meant.command)
                     else: controller.release(screen, meant.command)
          for step in done:
            screen.mouse = step.mouse
            if leftButton in screen.mouse.buttons: clicked.add controller.findSelected(screen)
    check clicked == [some(controls[1])]
    check screen.mouse.buttons == {}

# --- A finger ---

const
  (nextNumber, nameNumber, moreNumber, shirtNumber) = (1, 2, 3, 4)
  list = ShownPage(number: 5, controls: @[
    Control(number: nextNumber, area: area(500, 440, 100, 30)),
    Control(number: nameNumber, area: area(20, 100, 600, 20)),
    Control(number: moreNumber, area: area(20, 200, 600, 20), repeats: true),
    Control(number: shirtNumber, area: area(20, 300, 600, 20), isDraggable: true)],
    opening: Opening(turns: [none(int), some(nextNumber)]))
  (onName, onMore, onShirt) = (110, 210, 310) ## how far down these are

func touch(x, y: int; isDown = true): Touch = Touch(x: x, y: y, isDown: isDown)

func describe(events: seq[PlayerEvent]): seq[string] =
  result = @[]
  for event in events:
    result.add(if event.kind == commandBegun: $event.command
               elif event.mouse.buttons == {}: "up at " & $event.mouse.x
               else: "down at " & $event.mouse.x)

func moveAll(places: openArray[Touch]; page = list): seq[string] =
  ## What a finger does that comes down, moves and is lifted at these places.
  result = @[]
  var finger = Fingertip()
  for place in places: result.add finger.move(place, page).describe

suite "a finger on a touch screen":
  test "clicks where it came down, when it is lifted":
    for y in [onName, onShirt]:
      check moveAll([touch(300, y)]).len == 0
      check moveAll([touch(300, y), touch(306, y + 4), touch(306, y, false)]) ==
        ["down at 300", "up at 300"]

  test "turns the page when it moves to a side, and clicks nothing":
    for (goal, command) in [(200, nextPageCommand), (400, previousPageCommand)]:
      check moveAll([touch(300, onName), touch(goal, onName + 20), touch(10, onName),
                     touch(10, onName, false)]) == [$command]
      check moveAll([touch(300, onName), touch(goal, onName, false)]) == [$command]
    # Up or down, or not far enough, it means nothing.
    for (x, y) in [(300, onName + 90), (220, onName + 90), (260, onName)]:
      check moveAll([touch(300, onName), touch(x, y), touch(x, y, false)]).len == 0

  test "means nothing when it is the system that makes something of it":
    let start = Touch(x: 300, y: onName, isDown: true, isAtEdge: true)
    check moveAll([start, Touch(x: 400, y: onName, isDown: true, isAtEdge: true)]).len == 0
    check moveAll([start, Touch(x: 300, y: onName, isTaken: true)]).len == 0
    check moveAll([start, Touch(x: 300, y: onName)]).len == 2 # but it can click there

  test "changes the speed of a match, where there are no pages to turn":
    for (goal, command) in [(400, fasterCommand), (200, slowerCommand)]:
      check moveAll([touch(300, onName), touch(goal, onName)], ShownPage(number: 1)) == [$command]

  test "drags what can be dragged, from where it came down":
    check moveAll([touch(300, onShirt), touch(305, onShirt), touch(200, onShirt),
                   touch(200, onShirt, false)]) == ["down at 300", "down at 200", "up at 200"]

  test "is a mouse at once on a button that counts again and again":
    check moveAll([touch(300, onMore), touch(200, onMore), touch(200, onMore, false)]) ==
      ["down at 300", "down at 200", "up at 200"]

  test "is the right button once it has rested, but not on another page":
    for (page, isSame) in [(list, true), (ShownPage(number: 6), false)]:
      var finger = Fingertip()
      discard finger.move(touch(300, onShirt), list)
      check finger.isWaiting and finger.update(0.4, page).len == 0
      let pressed = finger.update(0.15, page)
      check finger.update(1.0, page).len == 0
      let after = pressed & finger.move(touch(100, onShirt), page) &
        finger.move(touch(100, onShirt, false), page)
      check after.mapIt((it.mouse.x, it.mouse.buttons)) == (
        if isSame: @[(300, {rightButton}), (100, {rightButton}), (100, {})] else: @[])

  test "does not count as resting once it has moved":
    var finger = Fingertip()
    for x in [300, 330]: discard finger.move(touch(x, onName), list)
    check not finger.isWaiting and finger.update(1.0, list).len == 0

# --- The wheel ---

func turnAll(rolls: openArray[Roll]): seq[Way] =
  ## The pages that a wheel turns.
  result = @[]
  var wheel = Wheel()
  for roll in rolls:
    let turning = wheel.turn(roll).page
    if turning.isSome: result.add turning.get

func flick(start: float; isUp = false): seq[Roll] =
  ## Two fingers move over a trackpad, and the system goes on more and more slowly for a second.
  const between = 0.008
  result = @[]
  let sign = if isUp: -0.1 else: 0.1
  var steps = @[1.0, 4, 13, 28, 41, 37]
  while steps[^1] > 1: steps.add floor(steps[^1] * 0.96)
  for i, step in steps: result.add Roll(notches: sign * step, at: start + between * i.float)

func roll(notches, at: float): Roll = Roll(notches: notches, at: at)

suite "the wheel of the mouse":
  test "turns a page with each notch, however fast they come":
    check turnAll([roll(1, 1), roll(1, 1.02), roll(-1, 1.04), roll(3, 5), roll(0, 5.1)]) ==
      [goesOn, goesOn, goesBack, goesOn]

  test "can have parts of a notch, which count together until it rests":
    check turnAll([roll(0.5, 1), roll(0.5, 1.1)]) == [goesOn]
    check turnAll([roll(0.5, 1), roll(0.5, 2)]).len == 0
    check turnAll([roll(-0.5, 1), roll(0.5, 1.1)]).len == 0

  test "is a trackpad that turns one page each time that the fingers move":
    check turnAll(flick(1)) == [goesOn]
    check turnAll(flick(1) & flick(1.4)) == [goesOn, goesOn]
    check turnAll(flick(1) & flick(1.1, isUp = true)) == [goesOn, goesBack]

  test "makes the mouse the device that is used, so that nothing glows":
    var use = DeviceUse(isController: true)
    let event = PlayerEvent(kind: wheelEvent, roll: roll(1, 1))
    check use.follow(@[event], MouseState()).len == 1
    check not use.isController

  test "changes an amount with each notch, and with a trackpad by a little of all that it moves":
    var wheel = Wheel()
    check [roll(1, 1), roll(1, 1.01), roll(-1, 1.02), roll(-3, 1.03)].mapIt(wheel.turn(it).steps) ==
      [1, 1, -1, -3]
    for isUp in [false, true]:
      let moved = flick(1, isUp)
      wheel = Wheel()
      let steps = moved.mapIt(wheel.turn(it).steps)
      check steps.sum == int(moved.mapIt(it.notches).sum / 4) and steps.allIt(abs(it) <= 2)

suite "what the wheel changes":
  func turnedBy(steps: int): WheelTurn =
    ## By that many notches at once.
    WheelTurn(page: some(if steps < 0: goesBack else: goesOn), steps: steps)

  func changeAt(controls: seq[Control]; x, y: int; turn: WheelTurn): Option[seq[MouseState]] =
    ## The clicks, after which the pointer is where it was.
    let mouse = MouseState(x: x, y: y)
    let events = Screen(mouse: mouse, page: ShownPage(controls: controls)).changeHere(turn)
    if events.isNone: return none(seq[MouseState])
    doAssert events.get.len == 0 or events.get[^1].mouse == mouse
    some(events.get.mapIt(it.mouse).filterIt(it.buttons != {}))

  test "is the amount that the pointer is on, or one of its buttons: more when it turns up":
    var controls: seq[Control] = @[]
    for number in 1 .. 4: # two amounts side by side
      controls.add Control(number: number, area: area(40 * number, 100, 20, 20),
                           steps: if number < 3: [some(1), some(2)] else: [some(3), some(4)])
    for (x, less) in [(45, 1), (70, 1), (95, 1), (125, 3), (150, 3), (175, 3)]:
      for (steps, number) in [(1, less), (-1, less + 1), (3, less), (-2, less + 1)]:
        let clicks = controls.changeAt(x, 110, turnedBy(steps))
        let (middle, y) = controls.find(number).get.middle
        check clicks.get == repeat(MouseState(x: middle, y: y, buttons: {leftButton}), abs(steps))
      check controls.changeAt(x, 110, WheelTurn()).get.len == 0 # it has not moved far enough
    for (x, y) in [(110, 110), (30, 110), (70, 90), (70, 121)]:
      check controls.changeAt(x, y, turnedBy(1)).isNone

  test "is a button with two ways, wherever the pointer is on it: back when it turns up":
    let controls = @[Control(number: 5, area: area(100, 40, 80, 20), steps: [some(5), some(5)]),
                     Control(number: 6, area: area(200, 40, 80, 20))]
    for x in [105, 175]:
      for (steps, half) in [(-1, 100 .. 139), (1, 140 .. 179)]:
        let clicks = controls.changeAt(x, 45, turnedBy(steps)).get
        check clicks.len == 1 and clicks[0].buttons == {leftButton}
        check clicks[0].x in half and clicks[0].y in 40 .. 59
      check controls.changeAt(x, 45, WheelTurn(steps: 1)).get.len == 0 # too little for a page
    check controls.changeAt(205, 45, turnedBy(1)).isNone

  test "is nothing while a button is held":
    let controls = @[Control(number: 5, area: area(0, 0, 80, 20), steps: [some(5), some(5)])]
    let screen = Screen(mouse: MouseState(x: 5, y: 5, buttons: {leftButton}),
                        page: ShownPage(controls: controls))
    check screen.changeHere(turnedBy(1)).get.len == 0

# --- Going back ---
# Where the Escape key leads, and B on a controller.

const
  backKeys = [escapeKey, backKey]
  menuWords = ["Competition", "Squad", "Manager"] ## Only the main menu has them all.
  paths = [@[ord(competitionsItem)], @[ord(competitionsItem), 0], @[ord(squadsItem)],
           @[ord(squadsItem), 0], @[ord(managersItem)], @[ord(transfersItem)],
           @[ord(optionsItem)], @[ord(optionsItem), ord(OptionsItem.choicesItem)],
           @[ord(optionsItem), ord(creditsItem)]]

proc newStudio(): tuple[script: Script; display: WindowDisplay] =
  let script = newScript()
  (script, newWindowDisplay(newExchange(), script,
                            newPhotos(openGameFiles(inventedFolder), Random(state: 1)),
                            readGameFonts().measure))

func isMenu(texts: seq[string]): bool = menuWords.allIt(it in texts)

proc showDone(display: Display) =
  var page = newPage(display.lettering)
  page.addDone
  display.show(page)

proc walk(back: int; steps: proc (path: seq[int]): int) =
  ## Go to each page from the main menu, and back with so many presses of a key. One more does
  ## nothing.
  var clicks = @newGameClicks
  for path in paths: clicks.add path & repeat(back, path.steps + 1)
  let folder = newFolder()
  let played = folder.playUntilClosed(newAutosave(folder / "autosave"), newGameNames,
                                      clicks & @saveAndQuit,
                                      leaves = false, skipsNews = true,
                                      gameFolder = inventedFolder)
  let texts = played.clicker.texts
  var first = texts.len - saveAndQuit.len # the clicks that end the game
  for i in countdown(paths.high, 0):
    let way = paths[i].len + paths[i].steps
    first -= way + 1
    for step in 1 ..< way: check texts[first + step].len > 0 and not texts[first + step].isMenu
    check texts[first + way].isMenu
    if back == stepBack: check texts[first + way + 1].len == 0

proc givesUpAlone(key: SpecialKey): bool =
  ## Does a key only end a text that is typed above the main menu, and not leave the page too?
  let (script, display) = newStudio()
  var isGivenUp = false
  script.press(key.code)
  display.untilBack(proc () = isGivenUp = display.askForKey("abc").kind == givesUp)
  isGivenUp

suite "going back":
  test "by one step leads from all that is opened from the main menu, but not from that":
    walk(stepBack, proc (path: seq[int]): int = path.len)

  test "with the Escape key leads to the main menu at once":
    walk(escape, proc (path: seq[int]): int = 1)

  test "does nothing where Done leads on":
    for key in backKeys:
      let (script, display) = newStudio()
      display.showDone
      script.press(key.code)
      expect ScriptOver: discard display.ask

  test "is the same as Done on a page that the player has opened":
    for key in backKeys:
      let (script, display) = newStudio()
      display.visit:
        display.showDone
        script.press(key.code)
        check display.ask == doneTarget
      display.showDone
      script.press(key.code)
      expect ScriptOver: discard display.ask

  test "is the answer that changes nothing":
    for key in backKeys:
      let (script, display) = newStudio()
      script.press(key.code)
      check not display.confirm(Message(title: "Title", text: "Really?"))

  test "leads from the choice of leagues, whose Done leads on":
    for key in backKeys:
      let (script, display) = newStudio()
      script.press(key.code)
      check display.chooseLeagues("0.9.0").isNone

  test "gives up a text, and with the Escape key also what is above the main menu":
    check backKey.givesUpAlone
    check not escapeKey.givesUpAlone
