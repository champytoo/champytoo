## Where pages are shown, and what the player does there.

import std/[options, times]
import ../sim/[clubs, lists]
import page

type
  Message* = object
    ## Something to tell or to ask, below the name of a team and in its colors.
    team*: ClubId
    competition*: Option[CompetitionId] ## the same with a competition instead
    heading*: string ## instead of the name, if no team is behind it
    colors*: Option[Colors] ## of a heading, if not those of the page before
    title*: string ## without one, the text below the name is a single line
    text*: string
    player*: Option[PlayerId] ## whose page can be seen before the message is answered
    squad*: Option[ClubId] ## or the players of this team
    isLine*: bool ## show the text as a single line in larger letters
    photo*: Photo
  TextRequest* = object
    ## Something for the player to type.
    title*, prompt*: string
    mostLetters*: int
    text*: string ## that is there already
  TypedKeyKind* = enum
    addsLetter, takesLetter, accepts, givesUp
  TypedKey* = object
    ## What the player presses while typing.
    case kind*: TypedKeyKind
    of addsLetter: letter*: string
    of takesLetter, accepts, givesUp: discard
  Display* = ref object of RootObj
    lettering*: Lettering
  DragRanges* = object
    ## Which targets change their part while something is dragged.
    stopped*: Slice[int] = 1 .. 0 ## these do not count; none, unless some are named
    woken*: Slice[int] = 1 .. 0 ## and these do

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

method finish*(display: Display) {.base, gcsafe.} =
  ## Let the page be seen as it is, though it asks for nothing.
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
  ## Was it on the left half of its target?
  true

method waitForRelease*(display: Display) {.base, gcsafe.} =
  ## Wait until no button is held any more.
  discard

method isPressed*(display: Display): bool {.base, gcsafe.} =
  ## Is a button pressed right now, wherever the pointer is?
  false

method pressedKey*(display: Display): Option[char] {.base, gcsafe.} =
  ## The key that was pressed last, if there was one.
  none(char)

method time*(display: Display): Duration {.base, gcsafe.} =
  ## The time that has passed since some moment.
  raise newException(CatchableError, "there is no clock here")

method letPass*(display: Display; time: Duration) {.base, gcsafe.} =
  ## Go on after some time.
  raise newException(CatchableError, "there is no clock here")

method tell*(display: Display; message: Message) {.base, gcsafe.} =
  ## Show a message until the player has read it.
  raise newException(CatchableError, "this display shows nothing")

method askAbout*(display: Display; message: Message; buttons: Page): int {.base, gcsafe.} =
  ## Show a message with more buttons than the one to leave it, and return which one was clicked.
  raise newException(CatchableError, "nobody is there to answer")

method showBusy*(display: Display; message: Message) {.base, gcsafe.} =
  ## Show what is being done, and go on at once.
  raise newException(CatchableError, "this display shows nothing")

method confirm*(display: Display; message: Message): bool {.base, gcsafe.} =
  ## Ask a question that is answered with yes or no.
  raise newException(CatchableError, "nobody is there to answer")

method askForKey*(display: Display; typed: string): TypedKey {.base, gcsafe.} =
  ## Wait for the next key for a text of which so much is typed.
  raise newException(CatchableError, "nobody is there to type")

method showPhoto*(display: Display; photo: Photo; longest: Duration) {.base, gcsafe.} =
  ## Show nothing but a photo, until a click, a key or the end of the time.
  raise newException(CatchableError, "this display shows nothing")
