## The port's own display: it tells the window what to paint, and finds out what is clicked.
##
## It runs on the thread of the game, and `exchange.nim` says what that shares with the window. A
## page is drawn as a whole first, and handed over when the game begins to wait for the player.

import std/[options, times]
import ../ui/[areas, bars, display, letters, mouse, page, typing]
import clickables, desk, drawing_board, exchange, hands, journal, keyboard, photos, player_input
export PageKind, PlayerLeft

type
  Grip = object
    ## What is dragged, and where the pointer took hold of it.
    area: Area
    x, y: int
  WindowDisplay* = ref object of Display
    exchange: Exchange
    board: DrawingBoard
    hands: Hands
    journal*: Journal ## of all that comes from the source
    desk*: Desk
    clickables: Clickables
    openPages*: OpenPages ## with names that were clicked, on top of each other
    opened: set[PageKind] ## which of them a click on a name opens at all
    grip: Option[Grip]
    wasLeft: bool ## was the last click on the left half of its target?
    canGoBack: bool ## to the front menu, with the Escape key
    shownAt: Option[Duration] ## since when the page can be seen
  DisplayState* = object
    ## What lasts from one page to the next.
    mouse: MouseState
    photo: PhotoChoice
  WentBack = object of CatchableError
    ## Raised where the game waits, when the player goes back to the front menu.

const
  outside = -2 ## the answer when something is dropped where no target is
  readingTime = initDuration(milliseconds = 2500) ## for a page that nobody has to answer
  glance = initDuration(milliseconds = 5) ## for a question that is asked again and again

proc newWindowDisplay*(exchange: Exchange; source: InputSource; photos: Photos;
                       lettering: Lettering; desk = Desk()): WindowDisplay =
  ## A display for the window at the other end of the exchange. The input comes from there too,
  ## unless there is another source.
  let journal = newJournal(source)
  WindowDisplay(exchange: exchange, board: newDrawingBoard(exchange, photos), journal: journal,
                hands: newHands(journal), desk: desk, lettering: lettering)

func photos*(display: WindowDisplay): Photos = display.board.photos
  ## What is behind the pages, for whoever chooses it by other rules.

func isQuiet*(display: WindowDisplay): bool =
  ## Has the player got an answer to all that they did?
  display.hands.isAtRest and not display.journal.isRepeating

func state*(display: WindowDisplay): DisplayState =
  DisplayState(mouse: display.hands.mouse, photo: display.photos.choice)

func resume*(display: WindowDisplay; state: DisplayState; notes: seq[Note]) =
  ## Go on from a quiet moment, and let everything happen that came after it.
  display.hands.mouse = state.mouse
  display.photos.use(state.photo)
  display.journal.repeat(notes)

proc whileOpen*(display: WindowDisplay; kind: PageKind; show: proc () {.gcsafe.}) =
  ## Show a page about a club, a player or a manager. When there are too many on top of each other,
  ## their names cannot be clicked any more.
  inc display.openPages[kind]
  defer: dec display.openPages[kind]
  show()

proc untilBack*(display: WindowDisplay; action: proc () {.gcsafe.}) =
  ## Do something that the Escape key ends at any page, however many are open.
  display.canGoBack = true
  try: action()
  except WentBack: discard
  finally: display.canGoBack = false

# Drawing

proc handOver(display: WindowDisplay) =
  ## Let the page be seen, but not if the player saw it before: the last one is enough then.
  if not display.journal.isRepeating: display.board.finish

proc settle(display: WindowDisplay) =
  ## The game begins to wait: let the page be seen as it is now.
  display.handOver
  if display.shownAt.isNone: display.shownAt = some(display.hands.time)
  display.exchange.tellControls(display.clickables.listControls(display.openPages))

proc add(display: WindowDisplay; page: Page) =
  display.board.add(page.strokes)
  for target in page.targets:
    display.clickables.add(target)
    if target.club.isSome: display.opened.incl clubPages
    if target.player.isSome: display.opened.incl playerPages
    if target.manager.isSome: display.opened.incl managerPages

proc begin(display: WindowDisplay; photo: Photo) =
  ## Begin a page on which nothing can be clicked yet.
  display.board.beginPage(photo, display.desk.today)
  display.clickables = Clickables()
  display.grip = none(Grip)
  display.shownAt = none(Duration)

method show(display: WindowDisplay; page: Page) =
  ## A button that is still held from the page before counts no more, or it would click here too.
  display.begin(page.photo)
  display.hands.letGo
  display.add(page)

method change(display: WindowDisplay; page: Page) = display.add(page)

method addNote(display: WindowDisplay; page: Page; area: Area) =
  ## The game goes on computing, so the note has to be seen before it waits again.
  display.board.add(page.strokes)
  display.handOver

method forget(display: WindowDisplay; number: int) = display.board.forget(number)

method finish(display: WindowDisplay) = display.settle

method letPlayersOpen(display: WindowDisplay; canOpen: bool) =
  if canOpen: display.opened.incl playerPages else: display.opened.excl playerPages

method letClubsOpen(display: WindowDisplay; canOpen: bool) =
  if canOpen: display.opened.incl clubPages else: display.opened.excl clubPages

# Waiting

proc wait(display: WindowDisplay; patience = none(Duration)) =
  ## Wait until the player does something, or until the end of the patience.
  display.settle
  display.exchange.noteWaiting(true)
  defer: display.exchange.noteWaiting(false)
  display.hands.wait(patience)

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

method pressedKey(display: WindowDisplay): Option[char] =
  let key = display.hands.takeKey
  if key.isSome: result = some(char(key.get and 0xFF))

method time(display: WindowDisplay): Duration = display.hands.time

method letPass(display: WindowDisplay; time: Duration) =
  let ending = display.time + time
  while (let rest = ending - display.time; rest > DurationZero): display.wait(some(rest))

method showPhoto(display: WindowDisplay; photo: Photo; longest: Duration) =
  display.begin(photo)
  display.settle
  let ending = display.time + longest
  while display.hands.held == {} and display.hands.takeKey.isNone:
    let rest = ending - display.time
    if rest <= DurationZero: return
    if not display.hands.hasMoved: display.wait(some(rest))
    display.hands.moveOn

# What is clicked

proc openPage(display: WindowDisplay; target: Target) =
  ## Show the page of whoever has their name on a target, if a click opens it.
  if target.club.isSome and clubPages in display.opened and
      display.desk.openClub(target.club.get): return
  if target.player.isSome and playerPages in display.opened:
    display.desk.openPlayer(target.player.get)
  elif target.manager.isSome and managerPages in display.opened:
    display.desk.openManager(target.manager.get)

proc pressButton(display: WindowDisplay; button: Target) =
  ## Let a button look pressed until it is let go.
  display.board.press(button)
  display.waitForRelease
  display.board.release(button)
  display.settle

proc click(display: WindowDisplay; target: Target) =
  ## Do what a click on a target does before it is told. A name leads to its page first.
  let mouse = display.hands.mouse
  if target.isHint: return
  if target.isDraggable:
    display.grip = some(Grip(area: target.area, x: mouse.x - target.area.x,
                             y: mouse.y - target.area.y))
    return
  if target.box.isSome: display.pressButton(target)
  display.hands.letGo
  display.openPage(target)

func isLeftOf(x: int; area: Area): bool = x <= area.x + area.width div 2
  ## Is it on the left half?

proc drop(display: WindowDisplay): Option[int] =
  ## What is dragged follows the pointer. When it is let go, the target below its middle counts.
  let (grip, mouse) = (display.grip.get, display.hands.mouse)
  let place = area(mouse.x - grip.x, mouse.y - grip.y, grip.area.width, grip.area.height)
  if display.hands.held != {}:
    display.board.drag(some(place))
    return none(int)
  display.grip = none(Grip)
  display.board.drag(none(Area))
  let (x, y) = (place.x + place.width div 2, place.y + place.height div 2)
  let target = display.clickables.findAt(x, y, display.openPages)
  if target.isNone: return some(outside)
  display.wasLeft = x.isLeftOf(target.get.area)
  some(target.get.number)

proc findAnswer(display: WindowDisplay): Option[int] =
  ## What the mouse asks for where it is now. On a page with nothing but `Done` a click anywhere is
  ## enough.
  if display.grip.isSome: return display.drop
  let isHeld = display.hands.held != {}
  let mouse = display.hands.mouse
  let target = display.clickables.findAt(mouse.x, mouse.y, display.openPages,
                                         onlyHints = not isHeld)
  if target.isSome:
    let isLeft = mouse.x.isLeftOf(target.get.area)
    display.click(target.get)
    display.wasLeft = isLeft
    return some(target.get.number)
  let only = display.clickables.onlyTarget(display.openPages)
  if isHeld and only.isSome and only.get.number == doneTarget:
    display.hands.letGo
    return some(doneTarget)

proc step(display: WindowDisplay): Option[int] =
  ## What the next key or the next step of the mouse asks for. The Enter key is the same as `Done`.
  let key = display.hands.takeKey
  if key == some(uint16(enterKey)): return some(doneTarget)
  if key == some(uint16(escapeKey)) and display.canGoBack:
    raise newException(WentBack, "the player has gone back to the front menu")
  display.hands.moveOn
  display.findAnswer

proc turnsByItself(display: WindowDisplay): bool =
  ## Is this one of the pages that nobody has to answer, as nobody leads a team?
  not display.canGoBack and display.desk.isUnattended and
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

# Texts

method address(display: WindowDisplay; message: Message; answers: Answers): Letter =
  display.desk.address(message, answers)

func toTypedKey(code: uint16): Option[TypedKey] =
  ## What a key means for a text, if anything.
  if code == uint16(enterKey): some(TypedKey(kind: accepts))
  elif code == uint16(escapeKey): some(TypedKey(kind: givesUp))
  elif code == uint16(backspaceKey): some(TypedKey(kind: takesLetter))
  elif code in uint16(' ') .. uint16('~'): some(TypedKey(kind: addsLetter, letter: $char(code)))
  else: none(TypedKey)

method askForKey(display: WindowDisplay; typed: string): TypedKey =
  display.exchange.tellTyping(typingOf(typed))
  defer: display.exchange.tellTyping(Typing())
  while true:
    let key = display.hands.takeKey
    if key == some(uint16(escapeKey)) and display.canGoBack:
      raise newException(WentBack, "the player has gone back to the front menu")
    if key.isSome and key.get.toTypedKey.isSome: return key.get.toTypedKey.get
    while display.hands.hasMoved: display.hands.moveOn
    if key.isNone: display.wait
