## Playing with the keyboard or with a finger, and where the keys and buttons for going back lead.
##
## Needs nothing of the original.

import std/[options, os, sequtils, unicode]
import helpers/[invented_worlds, own_games, port_display, suites]
import app/[controller, exchange, photos, player_input, steering, window_display]
import io/game_files
import play/menus/start
import sim/random
import ui/[controls, display, lettering, menus, page, page_parts]
from helpers/folders import newFolder

# --- Keys ---
# What the keys mean.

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
    for key in [escapeKey.code, "ö".runeAt(0).code]: check key.character == noCharacter

# --- The keyboard alone ---
# Playing with the keyboard alone.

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
    let controls = @[Control(number: 1, x: 0, y: 0, width: 20, height: 20),
                     Control(number: 2, x: 100, y: 0, width: 20, height: 20)]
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
# What a finger does on a touch screen.

const
  (nextNumber, nameNumber, moreNumber, shirtNumber) = (1, 2, 3, 4)
  list = ShownPage(number: 5, controls: @[
    Control(number: nextNumber, x: 500, y: 440, width: 100, height: 30, turnings: {toNextPage}),
    Control(number: nameNumber, x: 20, y: 100, width: 600, height: 20),
    Control(number: moreNumber, x: 20, y: 200, width: 600, height: 20, repeats: true),
    Control(number: shirtNumber, x: 20, y: 300, width: 600, height: 20, isDraggable: true)])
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
      check display.chooseLeagues("folder").isNone

  test "gives up a text, and with the Escape key also what is above the main menu":
    check backKey.givesUpAlone
    check not escapeKey.givesUpAlone
