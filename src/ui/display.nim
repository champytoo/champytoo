## Where pages are shown, and what the player does there.

import std/[math, monotimes, options, times]
import ../sim/[clubs, lists]
import controls, messages, page, page_parts, preferences, sounds

export controls.Way, controls.clicked, controls.step, preferences

# --- Ending ---
# Why a game ended.

type
  EndReason* = enum
    returned ## the program came to its end
    exited ## the player has quit
    failed
    left ## the player closed the window
  Ending* = object
    reason*: EndReason
    message*: string
    origin*: string ## where in the program it failed, for whoever looks for the mistake
  PlayerQuit* = object of CatchableError
    ## The player wants to go back to the first menu, or to leave the program if that is open. A
    ## display can raise it wherever it waits.

# --- Display ---
# What every display can do. The window has its own in `src/app/window_display.nim`, and the tests
# have others in `tests/helpers/displays.nim`.

type
  Message* = object
    ## Something to tell or to ask, below the name of a team and in its colors.
    team*: ClubId
    competition*: Option[CompetitionId] ## the same with a competition instead
    heading*: string ## instead of the name, if no team is behind it
    colors*: Option[Colors] ## of a heading, if not those of the page before
    title*: string
    text*: string
    player*: Option[PlayerId] ## whose page can be seen before the message is answered
    squad*: Option[ClubId] ## or the players of this team
    isLine*: bool ## show the text as a single line in larger letters
    photo*: Photo
    expectsYes*: bool ## The answer to this question is `Yes` for nearly everybody.
  TextRequest* = object
    ## Something for the player to type.
    title*, prompt*: string
    note*: string ## what is good to know about it, if the prompt does not say enough
    mostLetters*: int
    text*: string ## that is there already
    needsText*: bool ## Nothing, or nothing but spaces, is no answer.
    isPath*: bool ## It is a folder, whose path has signs that names do not have.
    hidesKeys*: bool ## Nobody is told how to type on a keyboard, but still with a controller.
  TypingHelp* = object
    ## What the page for a text says about how to type it.
    device*: Option[InputDevice] ## with which the player types
    controller*: ControllerLayout ## if it is one
  TypedKeyKind* = enum
    addsLetter, takesLetter, accepts, givesUp
    needsOtherHelp ## The player has begun to use another device.
  TypedKey* = object
    ## What the player presses while typing.
    case kind*: TypedKeyKind
    of addsLetter: letter*: string
    of takesLetter, accepts, givesUp, needsOtherHelp: discard
  KeyWait* = tuple[key: Option[char], passed: Duration]
  Display* = ref object of RootObj
    lettering*: Lettering
    settings*: Settings
    isVisiting*: bool ## The player has opened what is shown, so that `Done` leads back from it.
  DragRanges* = object
    ## Which targets change their part while something is dragged.
    stopped*: Slice[int] = 1 .. 0 ## these do not count; none, unless some are named
    woken*: Slice[int] = 1 .. 0 ## and these do
    goals*: seq[int]
      ## Where it does something to drop it. Only these can be reached without a mouse, if any are
      ## named.

const noticeableTime* = initDuration(milliseconds = 500)
  ## for a page about something that is done rarely, and often too fast to be seen

template visit*(display: Display; pages: untyped) =
  ## Show pages that the player has opened, and that lead back to where they were.
  let wasVisiting = display.isVisiting
  display.isVisiting = true
  try: pages
  finally: display.isVisiting = wasVisiting

method show*(display: Display; page: Page) {.base, gcsafe.} =
  ## Show a new page.
  raise newException(CatchableError, "this display shows nothing")

method change*(display: Display; page: Page) {.base, gcsafe.} =
  ## Draw some targets anew, and what is put back, on the page that is shown.
  raise newException(CatchableError, "this display shows nothing")

method addNote*(display: Display; page: Page; area: Area) {.base, gcsafe.} =
  ## Draw something in this area of the page that is shown, with nothing to click.
  raise newException(CatchableError, "this display shows nothing")

method forget*(display: Display; number: int) {.base, gcsafe.} =
  ## The area with this number needs to be remembered no longer.
  discard

method window*(display: Display): WindowState {.base, gcsafe.} = WindowState()
  ## What the window is like now. The player can change it at any time.

func controllerLayout*(display: Display): ControllerLayout =
  ## What the buttons of the controller are called, and what the player wants them to do.
  ControllerLayout(kind: display.window.controller,
                   isSwapped: swappedButtons in display.settings.preferences)

method fillScreen*(display: Display; fills: bool) {.base, gcsafe.} =
  ## Let the game fill the screen, or give it back its window.
  discard

method finish*(display: Display) {.base, gcsafe.} =
  ## Let the page be seen as it is, though it asks for nothing.
  discard

method keepShown*(display: Display; time: Duration) {.base, gcsafe.} =
  ## Let the page be seen for at least so long before another one comes.
  discard

method ask*(display: Display; ignored = none(int)): int {.base, gcsafe.} =
  ## Wait until a target other than the ignored one is clicked, and return its number. For one that
  ## can be dragged it comes as soon as it is picked up.
  raise newException(CatchableError, "nobody is there to answer")

method askFor*(display: Display; patience: Option[Duration]): Option[int] {.base, gcsafe.} =
  ## The same, but with an end to its patience: none if nothing is clicked for so long.
  raise newException(CatchableError, "nobody is there to answer")

method look*(display: Display): Option[int] {.base, gcsafe.} =
  ## The target that is clicked right now, or the hint that the pointer is on, if any.
  raise newException(CatchableError, "nobody is there to answer")

method askWhereDropped*(display: Display; ranges: DragRanges): Option[int] {.base, gcsafe.} =
  ## Wait until what is dragged is dropped, and return the number of the target below it, if any.
  raise newException(CatchableError, "nobody is there to answer")

method isDraggable*(display: Display; number: int): bool {.base, gcsafe.} =
  ## Is it a target that is dragged rather than clicked?
  false

method letPlayersOpen*(display: Display; canOpen: bool) {.base, gcsafe.} =
  ## Whether a click on a player opens his page.
  discard

method letClubsOpen*(display: Display; canOpen: bool) {.base, gcsafe.} =
  ## The same for the pages of clubs.
  discard

method wasRightButton*(display: Display): bool {.base, gcsafe.} =
  ## Was the last click made with the right button?
  false

method wasLeftHalf*(display: Display): bool {.base, gcsafe.} =
  ## Was it on the left half of its target? On a button with arrows a right click counts as that.
  true

proc stepOfClick*(display: Display): int = (if display.wasLeftHalf: -1 else: 1)
  ## Where the last click on a button with arrows leads: to the choice before, or to the next one.

method turning*(display: Display): Option[Way] {.base, gcsafe.} =
  ## Was it made with a button of a controller that turns the pages?
  none(Way)

proc turnPage*(display: Display; shown, count, step: int): int =
  ## The page to show after a step, from 1. Beyond the first and the last there is none, but the
  ## buttons of a controller go around.
  let next = shown + step
  if next in 1 .. count: next
  elif display.turning.isSome and count > 0: euclMod(next - 1, count) + 1
  else: shown

method waitForRelease*(display: Display) {.base, gcsafe.} =
  ## Wait until no button is held any more.
  discard

method isPressed*(display: Display): bool {.base, gcsafe.} =
  ## Is a button pressed right now, wherever the pointer is?
  false

const
  backCharacter* = '\e' ## for the Escape key, and for any other way to go back
  (fasterCharacter*, slowerCharacter*) = ('\1', '\2') ## for a finger that changes a match's speed

method pressedKey*(display: Display): Option[char] {.base, gcsafe.} =
  ## The key that was pressed last, if there was one.
  none(char)

method time*(display: Display): Duration {.base, gcsafe.} =
  ## The time that has passed since some moment.
  raise newException(CatchableError, "there is no clock here")

method play*(display: Display; sound: Sound) {.base, gcsafe.} =
  ## Let the player hear something. The game goes on at once.
  discard

method usePhotos*(display: Display; folder: string) {.base, gcsafe.} =
  ## Take the photos behind the next pages from this folder.
  discard

method mayReadFiles*(display: Display): bool {.base, gcsafe.} = true
  ## Does the system let the program see the player's files? If not, only they can change that.

method openFileSettings*(display: Display) {.base, gcsafe.} = discard
  ## Let the system show where they can.

method letPass*(display: Display; time: Duration) {.base, gcsafe.} =
  ## Go on after some time.
  raise newException(CatchableError, "there is no clock here")

method findKeyWithin*(display: Display; time: Duration): KeyWait {.base, gcsafe.} =
  ## Go on after some time, or as soon as a key is pressed. A display that does not hear of one
  ## meanwhile tells it when `pressedKey` is asked the next time.
  display.letPass(time)
  (none(char), time)

method address*(display: Display; message: Message; answers: Answers): Letter {.base, gcsafe.} =
  ## The message with all that the game knows of whoever is behind it, and with today's date.
  raise newException(CatchableError, "nobody knows what this message is about")

method isTold*(display: Display; message: Message): bool {.base, gcsafe.} = true
  ## Is there anybody who wants to read this?

proc open*(display: Display; photo: Photo; letter: Letter): int =
  ## Show a message. If it wants an answer, return the number of the target that was clicked.
  display.show(display.lettering.messagePage(photo, letter))
  result = 0
  case letter.answers
  of pleaseWait: display.finish
  of readIt, yesOrNo, yesNoOrBack: result = display.ask

proc open(display: Display; message: Message; answers: Answers): int =
  ## Show a message. If a button leads from there to something else, it is shown again afterwards.
  const elsewhere = 2
  let letter = display.address(message, answers)
  if message.player.isNone and message.squad.isNone: return display.open(message.photo, letter)
  result = elsewhere
  while result == elsewhere:
    var page = display.lettering.messagePage(message.photo, letter)
    if message.player.isSome: page.addFactfile(elsewhere, message.player.get)
    else: page.addSquad(elsewhere, message.squad.get)
    display.show(page)
    result = display.ask

proc tell*(display: Display; message: Message) =
  ## Show a message until the player has read it.
  if display.isTold(message): discard display.open(message, readIt)

proc askAbout*(display: Display; message: Message; buttons: Page): int =
  ## Show a message with more buttons than the one to leave it, and return which one was clicked.
  var page = display.lettering.messagePage(message.photo, display.address(message, readIt))
  page.strokes.add buttons.strokes
  page.targets.add buttons.targets
  display.show(page)
  display.ask

proc showBusy*(display: Display; message: Message; leastTime = DurationZero) =
  ## Show what is being done, and go on at once. The next page can come later than that is done, so
  ## that the player sees what it was. Only what is done rarely should take such a time.
  discard display.open(message, pleaseWait)
  display.keepShown(leastTime)

proc showProgress*(display: Display; part: float) =
  ## Show how much is done of what the page tells, from 0 to 1.
  var page = newPage(display.lettering)
  page.addProgress(part)
  display.addNote(page, bottomBar)

proc watchProgress*(display: Display; message: Message; leastTime = DurationZero;
                    patience = DurationZero): proc (part: float) {.gcsafe.} =
  ## Show what is being done, with a bar for how much of it. The result is to be called again and
  ## again with that, from 0 to 1. With some `patience`, what is done sooner shows no page.
  var shown = -1 # in percent; no page yet
  let begun = getMonoTime()
  result = proc (part: float) =
    let percent = int(100 * part)
    if percent == shown or shown < 0 and getMonoTime() - begun < patience: return
    if shown < 0: display.showBusy(message, leastTime)
    display.showProgress(percent / 100)
    shown = percent

proc confirm*(display: Display; message: Message): bool = display.open(message, yesOrNo).isYes
  ## Ask a question that is answered with yes or no.

proc confirmOrLeave*(display: Display; message: Message): Option[bool] =
  ## The same, but none if the player cancels it.
  let answer = display.open(message, yesNoOrBack)
  if answer == escapeTarget: none(bool) else: some(answer.isYes)

const
  noHelp* = TypingHelp() ## The page has no buttons and no cursor either, as in the original.
  keyboardHelp* = TypingHelp(device: some(keyboardDevice))

func controllerHelp*(layout: ControllerLayout): TypingHelp =
  TypingHelp(device: some(controllerDevice), controller: layout)

method typingHelp*(display: Display): TypingHelp {.base, gcsafe.} = noHelp
  ## What the page for a text says, for the device that the player uses now.

method askForKey*(display: Display; typed: string): TypedKey {.base, gcsafe.} =
  ## Wait for the next key for a text of which so much is typed.
  raise newException(CatchableError, "nobody is there to type")
