## What can be clicked on the page that is shown, and where the mouse is.

import std/options
import ../sim/lists
import areas, preferences

# --- Clicks ---
# What a clicked button stands for.

func clicked*[T: enum](buttons: typedesc[T]; number: int; first = 0): T =
  ## The value whose button was clicked, or only pointed at, on a page with one for each. They have
  ## their numbers in order, beginning with `first`.
  T.numbered(number - first).get

# --- Controls ---
# What can be clicked on the page that is shown, for whoever plays without a mouse.

type
  Turning* = enum
    ## Where a button leads that turns the pages of a screen.
    toPreviousPage, toNextPage
  Counter* = enum
    ## A button that changes one of two amounts side by side, such as a minimum and a maximum.
    lessOfFirst, moreOfFirst, lessOfSecond, moreOfSecond
  Counters* = array[Counter, int] ## the numbers of these buttons
  Amount* = tuple[less, more: int] ## the numbers of the two buttons that change it
  Control* = object
    number*: int ## tells it apart
    x*, y*, width*, height*: int
    turnings*: set[Turning]
    sideways*: set[Turning] ## the same for who goes left or right from the end of a row of the list
    counters*: Option[Counters] ## in the same row, with this one
    amount*: Option[Amount] ## that this button changes
    isEntry*: bool ## of a list, and not a button
    isDraggable*: bool
    repeats*: bool ## as long as the button is held
    hasTwoWays*: bool ## A click on its left half goes back, and one on its right half forward.
    landing*: Option[Area] ## where that will be which is dropped on it, if not on all of it
  Opening* = object
    ## What a page has for somebody without a mouse, such as where they begin.
    screen*: string ## Pages with the same one are one screen, on which the selection stays where it
                    ## is. A page without one is like no other.
    start*: Option[int] ## the number of what is selected first, if it is not `Done`
    isHome*: bool
      ## Whoever comes here begins anew on all other screens. It has no `Done`, so the Enter key
      ## presses what is selected.
    guarded*: Option[int]
      ## the number of a button there that Enter does not press, as many a player presses it again
      ## and again to get through the pages before
    takesPath*: bool ## What is typed here is a folder, whose path has signs that names do not have.
  ShownPage* = object
    number*: int ## counts all pages, so that a new one is noticed
    controls*: seq[Control]
    opening*: Opening
    crtEffects*: CrtEffects ## which the window shows
    swapsButtons*: bool ## those of a controller
    touch*: TouchInput ## what the player wants it to do

func middle*(control: Control): tuple[x, y: int] =
  ## The middle of a control.
  (control.x + control.width div 2, control.y + control.height div 2)

# --- Mouse ---
# The mouse, on the picture of 640x480.

type
  MouseButton* = enum
    leftButton, rightButton
    previousPageButton, nextPageButton ## which no mouse has: L1 and R1 of a controller
  MouseState* = object
    x*, y*: int
    buttons*: set[MouseButton]

func restingMouse*(): MouseState = MouseState(x: 320, y: 240)
  ## Where the mouse is before anybody moves it.

# --- Window ---
# What pages tell about the window, and about what the player holds in their hands.

type
  InputDevice* = enum
    mouseDevice, keyboardDevice, controllerDevice, touchDevice
  ControllerKind* = enum
    ## The buttons of controllers have different names in the same places.
    otherController, xboxController, playStationController, nintendoController, steamController
  ControllerLayout* = object
    kind*: ControllerKind
    isSwapped*: bool
      ## Of the four buttons, the lower and the right one do what the other one usually does, and so
      ## do the left and the upper one.
  WindowState* = object
    fillsScreen*: bool
    device*: InputDevice ## which the player has used last
    controller*: ControllerKind ## that is connected
