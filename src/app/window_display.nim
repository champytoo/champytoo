## ChampyToo's own display: it tells the window what to paint, and finds out what is clicked.
##
## It runs on the thread of the game, and `exchange.nim` says what that shares with the window. A
## page is drawn as a whole first, and handed over when the game begins to wait for the player.

import std/[options, strutils, times]
import ../io/game_files
import ../ui/[areas, controls, display, messages, page, page_parts, sounds, typing, wording]
import clickables, drawing_board, exchange, hands, photos, player_input, problems, shown_game

when defined(android): import android

export PageKind, PlayerLeft

type
  WindowDisplay* = ref object of Display
    exchange: Exchange
    board: DrawingBoard
    hands: Hands
    game*: ShownGame
    clickables: Clickables
    pageCount: int
    opening: Opening ## of the page that is shown
    openPages*: OpenPages ## with names that were clicked, on top of each other
    opened: set[PageKind] ## which of them a click on a name opens at all
    grip: Option[Grip] ## on what is dragged
    repeating: Option[Target] ## a button that is held, and counts again and again
    wasLeft: bool ## was the last click on the left half of its target?
    ways: WaysBack
    shownAt: Option[Duration] ## since when the page can be seen
    leastTime: Duration ## that it can be seen before the next one comes

const
  outside = -2 ## the answer when something is dropped where no target is
  readingTime = initDuration(milliseconds = 2500) ## for a page that nobody has to answer
  glance = initDuration(milliseconds = 10) ## for a question that is asked again and again

proc newWindowDisplay*(exchange: Exchange; source: InputSource; photos: Photos;
                       lettering: Lettering; game = ShownGame()): WindowDisplay =
  ## A display for the window at the other end of the exchange. The input comes from there too,
  ## unless there is another source.
  WindowDisplay(exchange: exchange, board: newDrawingBoard(exchange, photos),
                hands: newHands(source), game: game, lettering: lettering)

method usePhotos(display: WindowDisplay; folder: string) =
  display.board.photos.useFiles(openGameFiles(folder))

func photos*(display: WindowDisplay): Photos = display.board.photos
  ## What is behind the pages, for whoever chooses it by other rules.

proc whileOpen*(display: WindowDisplay; kind: PageKind; show: proc () {.gcsafe.}) =
  ## Show a page about a club, a player or a manager. When there are too many on top of each other,
  ## their names cannot be clicked any more.
  inc display.openPages[kind]
  defer: dec display.openPages[kind]
  display.visit: show()

proc untilBack*(display: WindowDisplay; action: proc () {.gcsafe.}) =
  ## Do something that the Escape key ends at any page, however many are open.
  display.ways.canJump = true
  try: display.visit(action())
  except WentBack: discard
  finally: display.ways.canJump = false

# --- Drawing ---

proc settle(display: WindowDisplay) =
  ## The game begins to wait: let the page be seen as it is now.
  if display.shownAt.isNone: display.shownAt = some(display.hands.time)
  display.board.finish
  display.exchange.finishPicture(ShownPage(
    number: display.pageCount, opening: display.opening,
    controls: display.clickables.listControls(display.openPages),
    wishes: WindowWishes(
      crtEffects: display.settings.crt.effects(display.window.isSoftScreen),
      isAmbient: blackBars notin display.settings.preferences,
      swapsButtons: swappedButtons in display.settings.preferences,
      touch: display.settings.touch)))

proc add(display: WindowDisplay; page: Page) =
  when defined(testing): page.refuseRepeats
  display.board.add(page.strokes)
  if page.isOnlyWatched:
    display.clickables = Clickables()
    return
  for target in page.targets:
    display.clickables.add(target)
    display.opened.incl target.pages

proc noteDay(display: WindowDisplay) =
  ## Let reports of problems say which day it is in the game.
  let today = display.game.today
  noteFact(dayFact, if today.isSome: today.get.shortDate else: "none")

proc begin(display: WindowDisplay; photo: Photo) =
  ## Begin a page on which nothing can be clicked yet.
  if display.shownAt.isSome: display.hands.letPassUntil(display.shownAt.get + display.leastTime)
  let fades = screenFades in display.settings.preferences
  display.board.beginPage(photo, display.game.today, fades)
  display.clickables = Clickables()
  inc display.pageCount
  display.opening = Opening()
  (display.grip, display.repeating) = (none(Grip), none(Target))
  (display.shownAt, display.leastTime) = (none(Duration), DurationZero)
  display.noteDay

proc notePage(display: WindowDisplay; page: Page) =
  ## Let reports of problems say which page is open, but nothing about the player. The name of a
  ## page can be about a manager or a folder.
  var name = page.opening.screen
  for typed in display.game.typedNames: name = name.replace(typed, "(a manager)")
  noteFact(pageFact, name.withoutPaths)

method show(display: WindowDisplay; page: Page) =
  ## A button that is still held from the page before counts no more, or it would click here too.
  display.notePage(page)
  display.begin(page.photo)
  display.hands.letGo
  (display.opening, display.ways) = (page.findOpening, page.findWays(display.ways.canJump))
  display.add(page)

method change(display: WindowDisplay; page: Page) = display.add(page)

method addNote(display: WindowDisplay; page: Page; area: Area) =
  ## The game goes on computing, so the note has to be seen before it waits again.
  display.noteDay
  display.board.add(page.strokes)
  display.board.finish
  display.exchange.finishPicture

method forget(display: WindowDisplay; number: int) = display.board.forget(number)

method play(display: WindowDisplay; sound: Sound) = display.exchange.play(sound)

method window(display: WindowDisplay): WindowState = display.exchange.readWindow

method fillScreen(display: WindowDisplay; fills: bool) = display.exchange.fillScreen(fills)

when defined(android):
  method mayReadFiles(display: WindowDisplay): bool = android.mayReadFiles() != 0

  method openFileSettings(display: WindowDisplay) = android.openFileSettings()

method finish(display: WindowDisplay) = display.settle

method keepShown(display: WindowDisplay; time: Duration) = display.leastTime = time

method letPlayersOpen(display: WindowDisplay; canOpen: bool) =
  if canOpen: display.opened.incl playerPages else: display.opened.excl playerPages

method letClubsOpen(display: WindowDisplay; canOpen: bool) =
  if canOpen: display.opened.incl clubPages else: display.opened.excl clubPages

# --- Waiting ---

template whileWaiting(display: WindowDisplay; body: untyped): untyped =
  ## Let the window know that the game does not compute now.
  display.settle
  display.exchange.noteWaiting(true)
  defer: display.exchange.noteWaiting(false)
  body

proc wait(display: WindowDisplay; patience = none(Duration)) =
  ## Wait until the player does something, or until the end of the patience.
  display.whileWaiting: display.hands.wait(patience)

method waitForRelease(display: WindowDisplay) =
  display.settle
  while display.hands.held != {}:
    if not display.hands.hasMoved: display.wait
    display.hands.moveOn

method isPressed(display: WindowDisplay): bool =
  ## Whoever asks this does so again and again, so it takes a moment.
  if display.hands.held == {} and not display.hands.hasMoved: display.wait(some(glance))
  while display.hands.held == {} and display.hands.hasMoved: display.hands.moveOn
  display.hands.held != {}

method pressedKey(display: WindowDisplay): Option[char] = display.hands.takeCharacter

method time(display: WindowDisplay): Duration = display.hands.time

method letPass(display: WindowDisplay; time: Duration) =
  let ending = display.time + time
  while (let rest = ending - display.time; rest > DurationZero): display.wait(some(rest))

method findKeyWithin(display: WindowDisplay; time: Duration): KeyWait =
  display.whileWaiting: result = display.hands.findKeyWithin(time)

# --- What is clicked ---

proc isHeldFor(display: WindowDisplay; button: Target; time: Duration): bool =
  ## Is a button still held after some time? It no longer is when the pointer has left it.
  display.whileWaiting: display.hands.areHolding(button.area, time)

proc letGo(display: WindowDisplay; button: Target) =
  ## Let a button look pressed until it is let go.
  display.repeating = none(Target)
  display.waitForRelease
  display.board.release(button)
  display.settle

proc click(display: WindowDisplay; target: Target) =
  ## Do what a click on a target does before it is told. A name leads to its page first.
  if target.isHint: return
  if target.isDraggable:
    display.grip = some(target.area.takeHold(display.hands.mouse))
    return
  if target.box.isSome:
    display.board.press(target)
    if target.repeats and display.isHeldFor(target, firstRepeat):
      display.repeating = some(target)
      return
    display.letGo(target)
  display.hands.letGo
  display.game.openPage(target, display.opened)

proc drop(display: WindowDisplay): Option[int] =
  ## What is dragged follows the pointer. When it is let go, the target below its middle counts.
  let place = display.grip.get.placeAt(display.hands.mouse)
  if display.hands.held != {}:
    display.board.drag(some(place))
    return none(int)
  display.grip = none(Grip)
  display.board.drag(none(Area))
  let (x, y) = place.middle
  let target = display.clickables.findAt(x, y, display.openPages)
  if target.isNone: return some(outside)
  display.wasLeft = target.get.area.isOnLeft(x)
  some(target.get.number)

proc findClicked(display: WindowDisplay): Option[int] =
  ## What the mouse clicks where it is now, or points at if that is enough.
  let mouse = display.hands.mouse
  let target = display.clickables.findAt(mouse.x, mouse.y, display.openPages,
                                         onlyHints = display.hands.held == {})
  if target.isNone: return none(int)
  let isLeft = target.get.area.isOnLeft(mouse.x) or
    target.get.hasArrows and rightButton in display.hands.held
  display.click(target.get)
  display.wasLeft = isLeft
  some(target.get.number)

proc findAnswer(display: WindowDisplay): Option[int] =
  ## What the mouse asks for where it is now. On a page with nothing but `Done` a click anywhere is
  ## enough.
  if display.grip.isSome: return display.drop
  let clicked = display.findClicked
  if clicked.isSome: return clicked
  let only = display.clickables.onlyTarget(display.openPages)
  if display.hands.held != {} and only.isSome and only.get.number == doneTarget:
    display.hands.letGo
    return some(doneTarget)
  none(int)

proc step(display: WindowDisplay): Option[int] =
  ## What the next key or the next step of the mouse asks for.
  if display.repeating.isSome:
    let button = display.repeating.get
    if display.isHeldFor(button, nextRepeat): return some(button.number)
    display.letGo(button)
  let key = display.hands.takeKey
  if display.ways.pressesDone(key, display.clickables, display.openPages): return some(doneTarget)
  display.ways.jump(key)
  if display.grip.isNone:
    let step = display.ways.findStep(key, display.clickables, display.openPages, display.isVisiting)
    if step.isSome: return step
  display.hands.moveOn
  display.findAnswer

proc turnsByItself(display: WindowDisplay): bool =
  ## Is this one of the pages that nobody has to answer, as nobody leads a team?
  not display.isVisiting and display.game.isUnattended and
    display.clickables.find(doneTarget, display.openPages).isSome

proc waitForAnswer(display: WindowDisplay; ignored: Option[int];
                   patience: Option[Duration]): Option[int] =
  display.settle
  let turnsByItself = display.turnsByItself
  let ending = if patience.isSome: some(display.time + patience.get)
               elif turnsByItself: some(display.shownAt.get + readingTime)
               else: none(Duration)
  while true:
    result = display.step
    if result.isSome and result != ignored: return
    if ending.isSome and display.time >= ending.get:
      return if patience.isNone: some(doneTarget) else: none(int)
    if display.hands.isIdle:
      display.wait(if ending.isSome: some(ending.get - display.time) else: none(Duration))

method ask(display: WindowDisplay; ignored = none(int)): int =
  display.waitForAnswer(ignored, none(Duration)).get

method askFor(display: WindowDisplay; patience: Option[Duration]): Option[int] =
  display.waitForAnswer(none(int), patience)

method look(display: WindowDisplay): Option[int] =
  ## Whoever asks this does so again and again, so it takes a moment.
  if display.hands.isIdle: display.wait(some(glance))
  display.step

method askWhereDropped(display: WindowDisplay; ranges: DragRanges): Option[int] =
  display.clickables.beginDragging(ranges)
  let number = display.ask
  display.clickables.endDragging(ranges)
  if number == outside: none(int) else: some(number)

method isDraggable(display: WindowDisplay; number: int): bool =
  display.clickables.isDraggable(number)

method wasRightButton(display: WindowDisplay): bool = display.hands.pressedLast == rightButton

method wasLeftHalf(display: WindowDisplay): bool = display.wasLeft

method turning(display: WindowDisplay): Option[Way] =
  case display.hands.pressedLast
  of previousPageButton: some(goesBack)
  of nextPageButton: some(goesOn)
  of leftButton, rightButton: none(Way)

# --- Texts ---

method address(display: WindowDisplay; message: Message; answers: Answers): Letter =
  display.game.address(message, answers)

method typingHelp(display: WindowDisplay): TypingHelp =
  if display.hands.device != controllerDevice: keyboardHelp
  else: controllerHelp(display.controllerLayout)

proc findPressed(display: WindowDisplay): Option[TypedKey] =
  ## The key that a click on a button of the page stands for.
  let clicked = display.findClicked
  if clicked == some(doneTarget): some(TypedKey(kind: accepts))
  elif clicked == some(giveUpTarget): some(TypedKey(kind: givesUp))
  else: none(TypedKey)

proc findKey(display: WindowDisplay): TypedKey =
  ## The next key that means something for a text.
  let help = display.typingHelp
  var found = none(TypedKey)
  while found.isNone:
    let key = display.hands.takeKey
    display.ways.jump(key)
    if key.isSome: found = key.get.toTypedKey
    elif display.typingHelp != help: found = some(TypedKey(kind: needsOtherHelp))
    else:
      display.hands.moveOn
      found = display.findPressed
      if found.isNone and display.hands.isIdle: display.wait
  found.get

method askForKey(display: WindowDisplay; typed: string): TypedKey =
  ## The window hears that a text is typed until it is finished, and not only while we wait here:
  ## else a key that comes in between would mean something else.
  display.exchange.tellTyping(typingOf(typed))
  var goesOn = false
  defer:
    if not goesOn: display.exchange.tellTyping(Typing())
  let key = display.findKey
  goesOn = key.kind notin {accepts, givesUp}
  key
