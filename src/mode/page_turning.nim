## Turning the pages of a list.

import ../ui/[bars, display, list_pages, page]

proc browse*(display: Display; count: int; makePage: proc (pages: Pages): Page {.gcsafe.}) =
  ## Show the pages until the player leaves them. Each is made anew when it is shown.
  var pages = Pages(shown: 1, count: count)
  while true:
    display.show(makePage(pages))
    var number = display.ask
    while number == previousTarget and pages.shown == 1 or
        number == nextTarget and pages.shown == count:
      number = display.ask
    case number
    of doneTarget: return
    of previousTarget: dec pages.shown
    of nextTarget: inc pages.shown
    else: discard # the page of a club or a player was open
