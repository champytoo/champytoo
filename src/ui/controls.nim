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
  Way* = enum
    ## Of all that goes step by step: to the page or the choice before and to the next one, or to
    ## less and to more of an amount.
    goesBack, goesOn
  Steps* = array[Way, Option[int]]
    ## The numbers of the buttons that lead one step that way. One button can do both, with arrows
    ## on its halves.
  Control* {.inheritable, pure.} = object
    ## What a player can go to or click.
    number*: int ## tells it apart
    area*: Area
    steps*: Steps ## of the amount that it changes, or of its own choices
    isDraggable*: bool
    repeats*: bool ## as long as the button is held
    landing*: Option[Area] ## where that will be which is dropped on it, if not on all of it
    isEntry*: bool ## of a list, and not a button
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
    turns*: Steps ## through the pages or tabs of the screen
    columns*: Steps ## the same for who goes left or right from the end of a row of the list
  WindowWishes* = object
    ## What the player has chosen that the window has to do.
    crtEffects*: CrtEffects
    isAmbient*: bool ## Are there colors around the picture, where the screen is not 4:3?
    swapsButtons*: bool ## those of a controller
    touch*: TouchInput
  ShownPage* = object
    number*: int ## counts all pages, so that a new one is noticed
    controls*: seq[Control]
    opening*: Opening
    wishes*: WindowWishes

func step*(way: Way): int = (if way == goesOn: 1 else: -1)

func x*(control: Control): int = control.area.x

func y*(control: Control): int = control.area.y

func width*(control: Control): int = control.area.width

func height*(control: Control): int = control.area.height

func middle*(control: Control): tuple[x, y: int] = control.area.middle

func hasArrows*(control: Control): bool =
  ## Does a click on its left half go back, and one on its right half forward?
  control.steps == [some(control.number), some(control.number)]

func changesAmount*(control: Control): bool =
  ## Is it one of the two buttons for less and for more?
  control.steps != default(Steps) and not control.hasArrows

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
    ## What the window is like, and what its device can do.
    fillsScreen*: bool
    canLeaveScreen*: bool = true ## Can it be one that does not fill the screen?
    canShowCrt*: bool = true ## Does the graphics card support the effects of a CRT?
    isSoftScreen*: bool ## Is the picture soft on it, even without them?
    device*: InputDevice ## which the player has used last
    controller*: ControllerKind ## that is connected
