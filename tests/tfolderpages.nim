## The page of a folder, on which the player looks for a game of the original.
##
## Needs nothing of the original.

import std/[options, sequtils, strutils]
import app/[navigation, player_event]
import io/texts
import port_display, suites
import ui/[bars, controls, display, import_pages, list_pages, page]

const
  firstRow = firstRowTarget
  longFolder = "/a/" & "Fußball/".repeat(40) & "the end"

func rowsOf(count: int): seq[FolderRow] =
  result = @[]
  for number in 1 .. count: result.add FolderRow(name: "Folder " & $number, note: "Folder")

proc show(count: int; path = "/home"): Studio =
  ## A display with the page of a folder on it.
  result = newStudio()
  result.display.show(folderPage(result.display.lettering, path, rowsOf(count),
                                 Pages(shown: 1, count: count.countPages)))
  result.display.finish

suite "the page of a folder":
  test "can be used with a controller":
    let studio = show(40)
    let controls = studio.controls
    var place = controls.filterIt(it.number == firstRow)[0]
    for number in firstRow ..< firstRow + rowsPerPage:
      check place.number == number
      let next = controls.findNext(place, down)
      require next.isSome
      place = next.get
    check place.number == doneTarget
    check controls.findNext(place, toRight).get.number == nextTarget
    check controls.findNext(place, toLeft).get.number == previousTarget

  test "shows the end of a long path, whatever is in it":
    let page = folderPage(newStudio().display.lettering, longFolder.readable, rowsOf(1),
                          Pages(shown: 1, count: 1))
    let shown = page.strokes.filterIt(it.kind == textStroke and it.text.endsWith("the end"))
    require shown.len > 0
    check shown[0].text.startsWith("...") and shown[0].textX > 0
    check readable("Cafe\u0301 日本") == "Cafe ??"
