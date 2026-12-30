## A game of the port's own beside the window, and what the app does around it.
##
## Needs nothing of the original.

import std/[atomics, monotimes, options, os, sequtils, strutils, times]
import helpers/[invented_worlds, port_display, suites]
import app/[arguments, controller, exchange, game_session, photos, player_input, problems, sdl,
            window, window_display]
import io/game_files
import sim/[bugs, random]
import ui/[areas, colors, controls, display, draw_commands, lettering, page, page_parts, typing]
import play/menus/menus as text_typing

# --- Games beside the window ---
# A game of the port's own beside the window, but without one: what goes from one thread to the
# other.

const
  timeLimit = initDuration(seconds = 20)
  longWork = 300 ## milliseconds
  (askButton, workButton, failButton) = (1, 2, 3)

proc playMenu(display: WindowDisplay) {.gcsafe.} =
  ## A game with one page, on which one can type, let it compute and let it fail.
  while true:
    var page = newPage(display.lettering, Photo(file: "gen_3.pcx"))
    for number in askButton .. failButton:
      page.addBox(area(100, 60 * number, 200, 40), box(green))
      page.targets.add Target(number: number, area: area(100, 60 * number, 200, 40),
                              box: some(box(green)))
    page.targets.add Target(number: doneTarget, area: bottomBar)
    display.show(page)
    case display.ask
    of askButton: discard display.askForText(TextRequest(title: "Title", mostLetters: 9))
    of workButton: sleep(longWork)
    of failButton: raise newException(ValueError, "it is broken")
    else: return

var timesWoken: Atomic[int]

type BrokenClock = ref object of InputSource

method time(source: BrokenClock): Duration = raise newException(ValueError, "the clock is broken")

proc start(): GameSession =
  startSession(openGameFiles(inventedFolder), Random(state: 1997), playMenu)

proc becomes(session: GameSession; isSo: proc (): bool): bool =
  ## Is it so before long?
  let began = getMonoTime()
  while getMonoTime() - began < timeLimit:
    if isSo(): return true
    sleep(1)
  false

proc waitForMenu(session: GameSession) =
  require session.becomes(proc (): bool = session.page.controls.len == failButton + 1)

proc press(session: GameSession; number: int) =
  session.waitForMenu
  let (x, y) = session.page.controls.filterIt(it.number == number)[0].middle
  for buttons in [{}, {leftButton}, {}]:
    session.sendMouse(MouseState(x: x, y: y, buttons: buttons))

proc endsAs(session: GameSession; reason: EndReason): bool =
  session.becomes(proc (): bool = session.ending.isSome) and session.ending.get.reason == reason

proc act(session: GameSession; mouse: var MouseState; events: seq[PlayerEvent]) =
  for event in events:
    if event.kind == mouseEvent:
      mouse = event.mouse
      session.sendMouse(mouse)
    elif event.kind == keyEvent: session.sendKey(event.code)

func isOn(mouse: MouseState; control: Control): bool =
  mouse.x in control.x ..< control.x + control.width and
    mouse.y in control.y ..< control.y + control.height

proc typeByController(session: GameSession): Option[char] =
  ## Go to the button for a text with a controller, press it, and return the letter that is chosen.
  var controller: Controller
  var mouse = restingMouse()
  proc screen(): Screen =
    Screen(page: session.page, mouse: mouse, typing: session.typing)
  let ask = session.page.controls.filterIt(it.number == askButton)[0]
  for _ in 1 .. failButton + 1:
    if mouse.isOn(ask): break
    session.act(mouse, controller.press(screen(), upCommand))
    session.act(mouse, controller.release(screen(), upCommand))
  session.act(mouse, controller.press(screen(), actionCommand))
  session.act(mouse, controller.release(screen(), actionCommand))
  if session.becomes(proc (): bool = session.typing.isTyping):
    session.act(mouse, controller.press(screen(), upCommand))
    discard session.becomes(proc (): bool = session.typing.lastLetter.isSome)
    session.typing.lastLetter
  else: none(char)

suite "a game of the port's own":
  test "takes clicks and ends when the player quits":
    let session = start()
    session.press(doneTarget)
    check session.endsAs(exited)

  test "hands over whole pictures":
    let session = start()
    session.waitForMenu
    check session.takeNews.drawings.countIt(it.kind == showCommand) == 1
    check session.takeNews.drawings.len == 0
    session.leave
    check session.endsAs(left)

  test "hands over a picture together with what can be clicked on it":
    let session = start()
    var news = session.takeNews
    check session.becomes(proc (): bool =
      if news.drawings.len == 0: news = session.takeNews
      news.drawings.len > 0)
    check news.page.controls.len == failButton + 1
    session.leave
    check session.endsAs(left)

  test "ends when the window is closed, whatever it waits for":
    for number in [askButton, workButton]:
      let session = start()
      session.press(number)
      session.leave
      check session.endsAs(left)

  test "says why it failed":
    let session = start()
    session.press(failButton)
    check session.endsAs(failed)
    check session.ending.get.message == "it is broken"

  test "says also why it failed before its first page or after its last one":
    let session = startSession(openGameFiles(inventedFolder), Random(state: 1997),
                               proc (display: WindowDisplay) = discard, BrokenClock())
    check session.endsAs(failed)
    check session.ending.get.message == "the clock is broken"

  test "says when it computes and when it waits":
    let session = start()
    session.waitForMenu
    sleep(longWork)
    check session.silence == DurationZero
    session.press(workButton)
    check session.becomes(proc (): bool = session.silence.inMilliseconds > longWork div 2)
    check session.becomes(proc (): bool = session.silence == DurationZero)
    session.leave
    check session.endsAs(left)

  test "wakes the window when there is something new, and only then":
    let session = start()
    session.waitForMenu
    session.wakeWith(proc () {.nimcall, gcsafe, raises: [].} = discard timesWoken.fetchAdd(1))
    sleep(longWork)
    let before = timesWoken.load
    session.press(askButton)
    check session.becomes(proc (): bool = timesWoken.load > before)
    sleep(longWork)
    let after = timesWoken.load
    sleep(longWork)
    check timesWoken.load == after
    session.leave
    check session.becomes(proc (): bool = session.ending.isSome and timesWoken.load > after)

  test "can be played with a controller":
    let session = start()
    session.waitForMenu
    check session.typeByController.isSome
    session.leave
    check session.endsAs(left)

# --- The drawing queue ---
# The window must get whole pictures, and nothing twice.

func fill(color: uint8): DrawCommand = DrawCommand(kind: fillCommand, color: color)

func show(): DrawCommand = DrawCommand(kind: showCommand, canvas: shownScreen)

func colors(commands: seq[DrawCommand]): seq[uint8] = commands.mapIt(it.color)

suite "what waits to be painted":
  var queue: DrawingQueue
  queue.init

  test "is given only when the picture is finished":
    queue.add fill(1)
    queue.add show()
    check queue.take.len == 0
    queue.finish
    queue.add fill(2)
    check queue.take.colors == [1'u8, 0]
    check queue.take.len == 0
    queue.finish
    check queue.take.colors == [2'u8]

  test "is given up to what is on the screen while the original computes":
    queue.add fill(3)
    check queue.take(unfinished = true).len == 0
    queue.add show()
    queue.add fill(4)
    check queue.take(unfinished = true).colors == [3'u8, 0]
    check queue.take(unfinished = true).len == 0
    queue.finish
    check queue.take.colors == [4'u8]

# --- Fading ---
# Going from one photo to the next through a dark screen.

const halfTime = fadeTime / 2

let
  fade = DrawCommand(kind: fadeCommand)
  dot = DrawCommand(kind: fillCommand, box: area(0, 0, 1, 1), color: uint8(white))

func kinds(commands: seq[DrawCommand]): seq[DrawCommandKind] = commands.mapIt(it.kind)

proc countFades(preferences: set[Preference]; files: varargs[string]): int =
  ## How often the screen is to go dark while pages with these photos are shown.
  let exchange = newExchange()
  let display = newWindowDisplay(exchange, newScript(),
                                 newPhotos(openGameFiles(inventedFolder), Random(state: 1)),
                                 readGameFonts().measure)
  display.settings.preferences = preferences
  for file in files:
    var page = newPage(display.lettering)
    page.photo = Photo(file: file)
    display.show(page)
    display.finish
  exchange.takeDrawings.countIt(it.kind == fadeCommand)

suite "a fade":
  test "lets what follows wait until the screen is dark, and then come back":
    var fading = Fading()
    check fading.takeReady(@[dot]).kinds == [fillCommand]
    check not fading.isOn
    check fading.takeReady(@[fade, dot]).len == 0
    fading.goOn(halfTime)
    check fading.darkness in 0.49 .. 0.51
    check fading.takeReady(@[dot]).len == 0
    fading.goOn(fadeTime)
    check fading.darkness == 1
    check fading.takeReady(@[]).kinds == [fadeCommand, fillCommand, fillCommand]
    fading.goOn(halfTime)
    check fading.takeReady(@[dot]).kinds == [fillCommand]
    fading.goOn(fadeTime)
    check not fading.isOn

  test "comes when another photo is behind the next page, if the player wants it":
    let photos = ["GEN_1.PCX", "GEN_1.PCX", "GEN_2.PCX", "GEN_1.PCX"]
    check countFades({screenFades}, photos) == 3
    check countFades({}, photos) == 0

# --- Problems ---
# What a player can send along when the program fails.

suite "the report of a problem":
  test "says what was raised, and where in the program":
    var origin = ""
    try: raise newException(ValueError, "broken")
    except ValueError as problem: origin = problem.findOrigin
    check origin.startsWith("ValueError, called from 0x")
    check origin.count(" 0x") > 2 # whoever called is there too
  test "says which version it was":
    check version.count('.') == 2

# --- The command line ---
# The command line, and what the app does without one.

suite "the arguments":
  test "let selected controls glow, and keep no bug":
    let arguments = readArguments(@[])
    check arguments.hasGlow
    check arguments.keptBugs == {}

  test "come from the command line":
    let arguments = readArguments(@["--no-glow", "--keep-bug=" & $wrongFouler])
    check not arguments.hasGlow
    check arguments.keptBugs == {wrongFouler}
    check readArguments(@["--light-mixing=0.5"]).lightMixing == 0.5
    check readArguments(@["--translation=a=b.po"]).translationFile == "a=b.po"
    expect ValueError: discard readArguments(@["--light-mixing=2"])
    expect ValueError: discard readArguments(@["--resume"])
