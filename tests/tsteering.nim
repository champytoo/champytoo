## Playing with the keyboard alone.
##
## Needs nothing of the original.

import std/[options, sequtils]
import app/[controller, device_use, keyboard, player_event, steering]
import ui/[controls, mouse]
import suites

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

func codes(events: seq[PlayerEvent]): seq[uint16] = events.mapIt(it.code)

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
        [uint16(backspaceKey)]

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

  test "do not change what is done otherwise":
    let events = [toKey(uint16('a')), toMouse(MouseState(x: 3, y: 4))]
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
