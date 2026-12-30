## Play the original by script: press a control, type, wait until it waits, or let days pass.

import std/[deques, options, os, sequtils, times]
import display_twins, folders
import ../host/[addresses, computer, devices, original, processor]
import app/player_input
import original_saves/[original_memory, stored_games]

export folders

# --- Player ---
# Play the original by script: press a control, type, and wait until it waits.

type
  Player* = ref object
    original*: Original
    answer*: ref Option[int32] ## of the routine that a test has called, once it returns
    script: Deque[MouseState]
    requests: int ## for input, since the script last did something

const
  quietRequests = 30 ## this many with nothing to do mean that the original waits for the player
  requestsPerStep = 3
  startTime = 883656000 ## 1 January 1998, noon
  doneControl* = 99

let comparesDisplays = existsEnv("COMPARE_DISPLAYS")
  ## Let ChampyToo's own display show each page of ChampyToo too, and compare it with the host's.

proc actOnRequest(player: Player) =
  ## Do the next step of the script, or let the test go on once the original has nothing left to do.
  inc player.requests
  template input: untyped = player.original.computer.input
  if input.interrupted.isSome or input.mouseWaiting: return
  if player.script.len > 0:
    if player.requests >= requestsPerStep:
      input.moveMouse(player.script.popFirst)
      player.requests = 0
  elif player.requests > quietRequests:
    player.requests = 0
    let original = player.original
    original.computer.whenAnswered(proc () = original.pause)

proc newPlayer*(options = OriginalOptions(); writtenFolder = newFolder();
                folder = gameFolder): Player =
  ## Somebody who starts the game, always at the same time. With a `writtenFolder` of somebody else
  ## they have the same saves.
  let disk = newDisk(folder, writtenFolder)
  let clock = newRepeatableClock(fromUnix(startTime))
  var options = options
  if comparesDisplays and options.watch == nil and options.format == latest:
    options.watch = watchWithTwin()
  result = Player(original: newOriginal(disk, clock, options))
  let player {.cursor.} = result # or the two would keep each other in memory
  result.original.computer.onRequest = proc (computer: Computer) = player.actOnRequest

proc wait*(player: Player) =
  ## Let the original run until it waits for the player.
  let ending = player.original.resume
  if ending.isSome:
    raise newException(CatchableError, $ending.get.reason & ": " & ending.get.message)

proc queueClick(player: Player; x, y: int; button: MouseButton) =
  for buttons in [{}, {button}, {}]:
    player.script.addLast MouseState(x: x, y: y, buttons: buttons)

proc click*(player: Player; x, y: int; button = leftButton) =
  ## Click at a place on the picture.
  player.queueClick(x, y, button)
  player.wait

proc start*(player: Player) =
  ## Start the original, and leave the logos with a click, up to the front menu.
  player.wait
  player.click(320, 240)

proc controls*(player: Player): seq[Control] =
  ## What can be clicked now.
  player.original.computer.memory.readControls

proc controlNumbers*(player: Player): seq[int] =
  player.controls.mapIt(it.number)

proc has*(player: Player; number: int): bool =
  ## Is there a control with this number?
  number in player.controlNumbers

proc readControl(player: Player; number: int): Control =
  for control in player.controls:
    if control.number == number: return control
  raise newException(ValueError, "no control " & $number & " here")

proc computer*(player: Player): Computer = player.original.computer

proc perform*(player: Player; task: proc () {.gcsafe.}) =
  ## Do something that calls the original's routines.
  player.original.perform(task)

proc press*(player: Player; number: int; button = leftButton) =
  ## Click in the middle of the control with this number.
  let (x, y) = player.readControl(number).middle
  player.click(x, y, button)

proc hold*(player: Player; number: int) =
  ## Press a control, and do not let go until all is quiet again.
  let (x, y) = player.readControl(number).middle
  for buttons in [{}, {leftButton}]:
    player.script.addLast MouseState(x: x, y: y, buttons: buttons)
  player.wait
  player.script.addLast MouseState(x: x, y: y)
  player.wait

proc pressLast*(player: Player; number: int): Ending =
  ## Press a control that ends the program, and return why it says that it ended.
  let (x, y) = player.readControl(number).middle
  player.queueClick(x, y, leftButton)
  player.original.resume.get

proc dragTo*(player: Player; number, targetX, targetY: int; button = leftButton) =
  ## Drag a control to a place, and wait until it has landed.
  let (x, y) = player.readControl(number).middle
  for (stepX, stepY, buttons) in [(x, y, {}), (x, y, {button}), (targetX, targetY, {button}),
                                  (targetX, targetY, {button}), (targetX, targetY, {})]:
    player.script.addLast MouseState(x: stepX, y: stepY, buttons: buttons)
  player.wait

proc drag*(player: Player; number, target: int; button = leftButton) =
  ## Drag a control onto another.
  let (x, y) = player.computer.memory.readControl(target).middle # it may only wake now
  player.dragTo(number, x, y, button)

proc isDraggable*(player: Player; number: int): bool =
  ## Is there a control with this number that can be dragged?
  player.has(number) and player.computer.memory.isDraggable(number)

proc pressLeftHalf*(player: Player; number: int) =
  ## Click on a control left of its middle, where that means something else.
  let control = player.readControl(number)
  player.click(control.x + control.width div 4, control.middle.y)

proc holdAt*(player: Player; number: int; places: varargs[(int, int)]) =
  ## Press a control, move to each of these places, and do not let go.
  let (x, y) = player.readControl(number).middle
  player.script.addLast MouseState(x: x, y: y)
  for (x, y) in @[(x, y)] & @places:
    player.script.addLast MouseState(x: x, y: y, buttons: {leftButton})
  player.wait

proc moveMouse*(player: Player; mouse: MouseState) =
  ## Move the mouse when the original next runs.
  player.script.addLast mouse

proc pictureChecksum*(player: Player): uint32 =
  ## A number that changes when any pixel on the screen does.
  let picture = new Picture
  player.computer.card.copyPicture(player.computer.memory, picture[])
  result = 0
  for pixel in picture[]: result = result * 65599 + pixel

proc typeText*(player: Player; text: string) =
  ## Type `text` and press Enter.
  for letter in text: player.computer.input.pressKey(uint16(letter))
  player.computer.input.pressKey(enterKey.toBios)
  player.wait

proc close*(player: Player) =
  ## Give back its memory and its files, which are much.
  player.original.close
  removeDir(player.computer.disk.writtenFolder)

# --- Days ---
# Letting days pass without a human manager.

const
  step = initDuration(milliseconds = 100)
  leftoverSize = 0x80 ## more than all that this routine has on the stack

proc clearLeftovers*(computer: Computer) =
  ## How good a player of 27 to 30 can become depends in the original on what is left on the stack,
  ## as it forgets to set a number for that age. Let it find the same in both.
  computer.onReaching(findLevelAt, proc (computer: Computer) =
    zeroMem(computer.memory.place(computer.processor[esp] - leftoverSize, leftoverSize),
            leftoverSize))

proc playDays*(player: Player; count: int) =
  ## Go on for some days, up to the first moment of the last one.
  let original = player.original
  var day = player.computer.memory.read(todaysDayAt, uint8)
  var left = count
  player.computer.clearLeftovers
  player.computer.clock.setStep(step)
  player.computer.onRequest = proc (computer: Computer) =
    let now = computer.memory.read(todaysDayAt, uint8)
    if now == day: return
    day = now
    dec left
    if left == 0: computer.whenAnswered(proc () = original.pause)
  player.wait
