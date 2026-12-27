## Where pages are shown, and what the player does there.

import std/options
import page

type
  Display* = ref object of RootObj
    lettering*: Lettering
  DragRanges* = object
    ## Which targets change their part while something is dragged.
    stopped*: Slice[int] ## these do not count
    woken*: Slice[int] ## and these do

method show*(display: Display; page: Page) {.base, gcsafe.} =
  ## Show a new page.
  raise newException(CatchableError, "this display shows nothing")

method change*(display: Display; page: Page) {.base, gcsafe.} =
  ## Draw some targets anew, and what is put back, on the page that is shown.
  raise newException(CatchableError, "this display shows nothing")

method ask*(display: Display; ignored = none(int)): int {.base, gcsafe.} =
  ## Wait until a target other than the ignored one is clicked, and return its number. For one that
  ## can be dragged it comes as soon as it is picked up.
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

method wasRightButton*(display: Display): bool {.base, gcsafe.} =
  ## Was the last click made with the right button?
  false

method wasLeftHalf*(display: Display): bool {.base, gcsafe.} =
  ## Was it on the left half of its target?
  true
