## The screens that the player has been on since the main menu, for who goes from button to button.
##
## A new screen has a place to begin at. When the player comes back to a screen, such as the squad
## after the page of a player, they are where they left it.

import std/options
import ../ui/controls

type
  Place* = tuple[x, y: int] ## of the pointer
  Visit = object
    screen: string
    place: Place ## where the pointer was last
  Visits* = object
    page: int ## the number of the last one that was looked at
    screen: string ## of that page
    visits: seq[Visit] ## each screen once, and those that led to it before it

const doneControl* = 99

func find*(controls: seq[Control]; number: int): Option[Control] =
  for control in controls:
    if control.number == number: return some(control)
  none(Control)

func findStart(page: ShownPage): Option[Place] =
  ## What the page says, or else its `Done`.
  var start = none(Control)
  if page.opening.start.isSome: start = page.controls.find(page.opening.start.get)
  if start.isNone: start = page.controls.find(doneControl)
  if start.isSome: some(start.get.middle) else: none(Place)

func goBack(visits: var Visits; screen: string): Option[Place] =
  ## Where the player was on a screen, if they have been there. What came after it is over.
  for i, visit in visits.visits:
    if visit.screen == screen:
      result = some(visit.place)
      visits.visits.setLen(i + 1)
      return
  none(Place)

func note(visits: var Visits; place: Place) =
  ## Remember where the pointer is.
  if visits.screen == "": return
  if visits.visits.len == 0 or visits.visits[^1].screen != visits.screen:
    visits.visits.add Visit(screen: visits.screen)
  visits.visits[^1].place = place

func isNew*(visits: Visits; page: ShownPage): bool = page.number != visits.page
  ## Has nobody looked at this page yet?

func lookAt*(visits: var Visits; page: ShownPage; pointer: Place): Option[Place] =
  ## Where the pointer has to go on this page, if it is a new one.
  result = none(Place)
  if visits.isNew(page):
    let screen = page.opening.screen
    let isSame = screen != "" and screen == visits.screen
    (visits.page, visits.screen) = (page.number, screen)
    if page.opening.isHome: visits.visits = @[]
    if not isSame or page.opening.isHome:
      result = visits.goBack(screen)
      if result.isNone: result = page.findStart
  visits.note(result.get(pointer))
