## The window while a game runs beside it.

import std/[atomics, options, os, sequtils, times]
import helpers/[folders, suites, windows]
import app/[game_session, playing, sdl, window, window_display]
import play/menus/menus as text_typing
import sim/random
import ui/[areas, controls, display, lettering, page, page_parts, pictures]

var wasKept: Atomic[bool]

proc playOnePage(display: WindowDisplay) {.gcsafe.} =
  ## A game that is kept when the player leaves.
  display.show(newPage(display.lettering))
  try: discard display.ask
  except PlayerLeft:
    wasKept.store(true)
    raise

proc playUntilQuit(display: WindowDisplay) {.gcsafe.} =
  display.show(newPage(display.lettering))
  try: discard display.ask
  except PlayerQuit: discard

proc rest(display: WindowDisplay) {.gcsafe.} =
  ## A game that shows a page, and then waits longer than the screen stays on.
  display.show(newPage(display.lettering))
  discard display.askFor(some(initDuration(milliseconds = 600)))

proc keepMoving(display: WindowDisplay) {.gcsafe.} =
  ## A game that takes as long, but always shows something else.
  for number in 1 .. 12:
    var page = newPage(display.lettering)
    page.addTextBox(area(0, 0, 100, 20), $number, style(small, silver), box(darkBlue))
    display.show(page)
    discard display.askFor(some(initDuration(milliseconds = 50)))

var hasSeenWindow: Atomic[bool]

proc fillTheScreen(display: WindowDisplay) {.gcsafe.} =
  ## A game with a switch for that.
  display.show(newPage(display.lettering))
  let before = display.window.fillsScreen
  display.fillScreen(true)
  let after = display.window.fillsScreen # at once, for the next page
  discard display.askFor(some(initDuration(milliseconds = 200)))
  hasSeenWindow.store(not before and after and display.window.fillsScreen)

const someButton = area(100, 200, 200, 40)

proc computeAfterClick(display: WindowDisplay) {.gcsafe.} =
  ## A game that is busy after a click, and ends without another page.
  var page = newPage(display.lettering)
  page.addTextBox(someButton, "", style(small, silver), box(darkBlue))
  page.targets.add Target(number: doneTarget, area: someButton, box: some(box(darkBlue)))
  display.show(page)
  discard display.ask
  sleep(600)

var helpSeen: Atomic[TypingHelp]

proc typeOneText(display: WindowDisplay) {.gcsafe.} =
  discard display.askForText(TextRequest(title: "Title", mostLetters: 9))
  helpSeen.store(display.typingHelp)

var touched: array[2, Atomic[int]] ## what a tap and a swipe on a touch screen have clicked

proc touchList(display: WindowDisplay) {.gcsafe.} =
  ## A game whose player touches the middle of a page, twice: the second time to turn it.
  const (row, previousTarget, nextTarget) = (3, 1, 2)
  for i, goal in [480.0, 300.0]:
    var page = newPage(display.lettering)
    page.addTextBox(area(0, 220, 640, 40), "A name", style(small, silver), box(darkBlue))
    page.targets.add Target(number: row, area: area(0, 220, 640, 40))
    page.addBottom(previousTarget, nextTarget)
    display.show(page)
    discard display.askFor(some(initDuration(milliseconds = 100))) # until it can be seen
    {.cast(gcsafe).}:
      pushTouch(EVENT_FINGER_DOWN, 480, 360)
      pushTouch(EVENT_FINGER_MOTION, goal, 360)
      pushTouch(EVENT_FINGER_UP, goal, 360)
    touched[i].store(display.askFor(some(initDuration(seconds = 5))).get(-1))

var turned: array[3, Atomic[int]] ## what the wheel has clicked, or -1 for nothing

proc turnList(display: WindowDisplay) {.gcsafe.} =
  ## A game whose player turns the wheel by two notches while the first page is still there, and
  ## then back.
  const (previousTarget, nextTarget) = (1, 2)
  for i, notches in [@[-1.0, -1.0], @[], @[1.0]]:
    if i != 1:
      var page = newPage(display.lettering)
      page.addBottom(previousTarget, nextTarget)
      display.show(page)
      discard display.askFor(some(initDuration(milliseconds = 100))) # until it can be seen
    {.cast(gcsafe).}:
      for y in notches: pushWheel(y)
    let patience = initDuration(milliseconds = if notches.len > 0: 5000 else: 100)
    turned[i].store(display.askFor(some(patience)).get(-1))

var amount: Atomic[int] ## that the wheel has chosen

proc chooseAmount(display: WindowDisplay) {.gcsafe.} =
  ## A game whose player quickly turns the wheel up by four notches over an amount, and then back by
  ## one.
  const (row, stepper) = (area(20, 340, 600, 40), Stepper(first: 1, room: 11))
  var page = newPage(display.lettering)
  page.addStepper(row, row.columns([1, 4])[0], stepper, "0")
  display.show(page)
  discard display.askFor(some(initDuration(milliseconds = 100))) # until it can be seen
  {.cast(gcsafe).}:
    pushMotion(100, 100) # where it was when the window opened
    pushMotion(480, 540) # onto the number
    for y in [1.0, 1, 2, -1]: pushWheel(y)
  while (let number = display.askFor(some(initDuration(milliseconds = 500))); number.isSome):
    let change = stepper.findChange(number.get)
    amount += (if change == some(more): 1 elif change == some(less): -1 else: 100)
    var part = newPage(display.lettering)
    part.showAmount(row, stepper, $amount.load)
    display.change(part)

proc takeScreenshots(display: WindowDisplay) {.gcsafe.} =
  ## A game whose player presses F12 twice. The files have the second in their names.
  display.show(newPage(display.lettering))
  for _ in 1 .. 2:
    discard display.askFor(some(initDuration(milliseconds = 1100)))
    {.cast(gcsafe).}: pushKey(SDLK_F12)
  discard display.askFor(some(initDuration(milliseconds = 300)))

proc begin(game: Game): GameSession =
  ## A game without any files.
  startSession(Random(state: 1), game)

suite "a window with a game":
  test "lets a finger click on a page, and turn it":
    let window = new GameWindow
    window.openUsual
    let session = begin(touchList)
    check window.play(session).reason == exited
    check [touched[0].load, touched[1].load] == [3, 2]
    window[].close

  test "turns one page after the other with the wheel":
    let window = new GameWindow
    window.openUsual
    let session = begin(turnList)
    check window.play(session).reason == exited
    check [turned[0].load, turned[1].load, turned[2].load] == [2, -1, 1]
    window[].close

  test "changes the amount below the pointer with each notch of the wheel":
    let window = new GameWindow
    window.openUsual
    let session = begin(chooseAmount)
    check window.play(session).reason == exited
    check amount.load == 3
    window[].close

  test "saves screenshots, and shows what each is called, but not on the next one":
    let window = new GameWindow
    window.openUsual
    let (pictures, session) = (newFolder() / "Pictures", begin(takeScreenshots))
    check window.play(session, pictureFolder = some(pictures)).reason == exited
    let files = toSeq(walkFiles(pictures / "champytoo-*.png"))
    check files.len == 2 and readFile(files[0]) == readFile(files[1])
    window[].savePicture(pictures / "now.png")
    check readFile(pictures / "now.png") != readFile(files[0])
    window[].close

  test "fills the screen when the game asks for it":
    let window = new GameWindow
    window.openUsual
    let session = begin(fillTheScreen)
    check window.play(session).reason == exited
    check window[].state.fillsScreen and hasSeenWindow.load
    window[].close

  test "shows a football at the end of what was selected with the keyboard, while it computes":
    let window = new GameWindow
    window.openUsual
    for key in [SCANCODE_DOWN, SCANCODE_RETURN]: pushLetter(key)
    let session = begin(computeAfterClick)
    check window.play(session).reason == exited
    window[].select(none(Area)) # nothing glows any more
    check window[].colorAt((435, 323)).red > 200 # its upper edge, which is white
    check window[].colorAt((300, 323)).red < 50
    window[].close

  test "tells it whether the player uses a controller, so that it can say how to type":
    let window = new GameWindow
    window.openUsual
    for help in [controllerHelp(ControllerLayout()), keyboardHelp]:
      if help != keyboardHelp: pushGamepadButton(GAMEPAD_BUTTON_START, isDown = true)
      else: pushKey(SDLK_RETURN)
      let session = begin(typeOneText)
      check window.play(session).reason == exited
      check helpSeen.load == help
    window[].close

  test "lets the screen go dark while nothing happens, but not while the game goes on":
    let window = new GameWindow
    window.openUsual
    for (game, mayDim) in [(Game(rest), true), (Game(keepMoving), false)]:
      let session = begin(game)
      check window.play(session, dimsAfter = initDuration(milliseconds = 200)).reason == exited
      check screenSaverEnabled() == mayDim
    window[].close

  test "lets the game go on after somebody quits, but not after they close the window":
    let window = new GameWindow
    window.openUsual
    for reason in [exited, left]:
      if reason == exited: pushText("*") else: pushChange(EVENT_QUIT)
      let session = begin(playUntilQuit)
      check window.play(session).reason == reason
    window[].close

suite "a window that fails":
  test "ends the program only after the game is kept":
    let window = new GameWindow
    window.openUsual
    let session = begin(playOnePage)
    var count: cint
    let windows = getWindows(count)
    destroyRenderer(getRenderer(windows[0])) # as if the graphics card was gone
    sdlFree(windows)
    expect SdlError: discard window.play(session)
    check wasKept.load
    check session.ending.isSome and session.ending.get.reason == left
    window[].close
