## The page of a folder, on which the player looks for something.
##
## Needs nothing of the original.

import std/[options, sequtils, strutils]
import app/[navigation, player_input]
import io/texts
import port_display, suites
import ui/[controls, display, list_pages, menus, page, page_parts]

const
  firstRow = firstFolderTarget
  longFolder = "/a/" & "Fußball/".repeat(40) & "the end"

func viewOf(path: string; count: int): FolderView =
  ## A folder with so many others in it.
  result = FolderView(title: "Look", path: path, pages: Pages(shown: 1, count: count.countPages))
  for number in 1 .. count: result.rows.add FolderRow(name: "Folder " & $number, note: "Folder")

proc show(count: int; path = "/home"): Studio =
  ## A display with the page of a folder on it.
  result = newStudio()
  result.display.show(folderPage(result.display.lettering, viewOf(path, count)))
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
    let page = folderPage(newStudio().display.lettering, viewOf(longFolder.readable, 1))
    let shown = page.strokes.filterIt(it.kind == textStroke and it.text.endsWith("the end"))
    require shown.len > 0
    check shown[0].text.startsWith("...") and shown[0].textX > 0
    check readable("Cafe\u0301 日本\n") == "Cafe 日本?"
