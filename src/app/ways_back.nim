## How the player leaves a page with a key: with `Done`, to the front menu at once, or by one step.

import std/options
import ../ui/[bars, page]
import clickables, keyboard

type
  WaysBack* = object
    ## Where the player can go back to from the page that is shown.
    button*: Option[int] ## see `back` of a page
    canJump*: bool ## to the front menu, with the Escape key
    endsProgram*: bool ## as the page says
  WentBack* = object of CatchableError
    ## Raised where the game waits, when the player jumps to the front menu.

func findWays*(page: Page; canJump: bool): WaysBack =
  WaysBack(button: page.back, canJump: canJump, endsProgram: page.endsProgram)

func pressesDone*(ways: WaysBack; key: Option[uint16]): bool =
  ## The Enter key is the same as `Done`, but nobody should end the program with it by accident.
  key == some(uint16(enterKey)) and not ways.endsProgram

proc jump*(ways: WaysBack; key: Option[uint16]) =
  ## Leave all pages above the front menu, if that is what a key means.
  if key == some(uint16(escapeKey)) and ways.canJump:
    raise newException(WentBack, "the player has gone back to the front menu")

func findStep*(ways: WaysBack; key: Option[uint16]; clickables: Clickables; open: OpenPages;
               isVisiting: bool): Option[int] =
  ## The button that leads one step back, if a key asks for that and there is one: many pages only
  ## lead on. `Done` leads back from those that the player has opened.
  if key notin [some(uint16(escapeKey)), some(uint16(backKey))]: none(int)
  elif ways.button.isSome: ways.button
  elif isVisiting and clickables.find(doneTarget, open).isSome: some(doneTarget)
  else: none(int)
