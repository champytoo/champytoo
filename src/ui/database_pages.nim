## The pages of the database editor.

import std/options
import ../sim/games
import bars, languages, list_pages, menu, page, start_menu

type
  RecordRow* = object
    ## Somebody in a list, or a team.
    name*, country*, club*: string
  FieldRow* = object
    ## A field of a record, and what is in it.
    name*, value*: string
    color*: Option[PaletteColor] ## if that is a color
  WordRow* = object
    ## Something that can be chosen for a field.
    text*: string
    color*: Option[PaletteColor]

const
  cornerTarget* = 98 ## the button below the title: to add, to delete, or to leave empty
  firstRowTarget* = 2
  recordWeights = [6, 4, 4]
  fieldColumns = 2
  fieldLines = 16
  fieldsPerPage* = fieldColumns * fieldLines
  fieldWeights = [4, 5]
  wordColumns = 4
  wordLines = 15
  wordsPerPage* = wordColumns * wordLines
  gridArea = area(20, 105, 601, 331)
  gridMargin = 2
  sampleWidth = 24 ## of a color
  gap = 4

func databaseMenu*(lettering: Lettering; kinds: openArray[string]): Page =
  ## Which part of the database to change.
  var menu = Menu(photo: anyPhoto, title: editItem.trName)
  for number, kind in kinds: menu.items.add MenuItem(text: kind, number: number)
  menuPage(lettering, Game(), menu)

func addCorner(page: var Page; text: string) =
  if text != "":
    page.addButton(factfileArea, [text], some(cornerTarget), style(tiny, white), box(gray))

func recordsPage*(lettering: Lettering; title, subtitle, corner: string; rows: seq[RecordRow];
                  pages: Pages): Page =
  ## Some records, of which these rows are on this page.
  result = listPage(lettering, Game(), title, titleColors, subtitle, pages)
  result.addCorner(corner)
  for i, row in rows:
    let cells = recordWeights.cells(i)
    let whole = area(cells[0].x, cells[0].y, cells[2].x + cells[2].width - cells[0].x,
                     cells[0].height)
    result.addTarget(firstRowTarget + i, whole)
    result.writeLeft(cells[0], " " & row.name, style(large, silver))
    result.writeLeft(cells[1], row.country, style(small, softYellow))
    result.writeLeft(cells[2], row.club, style(small, orange))

func gridPage(lettering: Lettering; title, subtitle, corner: string; pages: Pages): Page =
  ## A page for many small things in columns.
  result = newPage(lettering)
  result.addTitle(title)
  result.addSubtitle(subtitle)
  if pages.count > 1:
    result.addPageCount(pages.shown, pages.count)
    result.addBottom(previousTarget, nextTarget)
  else: result.addDone
  result.addShade(gridArea)
  result.addCorner(corner)

func gridCell(i, columns, lines: int): Area =
  gridArea.inside(gridMargin).columns(columns)[i div lines].rows(lines)[i mod lines].inside(1)

func writeValue(page: var Page; place: Area; text: string; color: Option[PaletteColor];
                style: Style) =
  ## Write a word, behind a sample if it is that of a color.
  var place = place
  if color.isSome:
    page.addBox(area(place.x, place.y + 1, sampleWidth, place.height - 3), box(color.get))
    place.x += sampleWidth + gap
    place.width -= sampleWidth + gap
  page.writeLeft(place, text, style)

func recordPage*(lettering: Lettering; title, subtitle: string; fields: seq[FieldRow];
                 pages: Pages): Page =
  ## The fields of a record that are on this page. Each can be changed.
  result = gridPage(lettering, title, subtitle, tr"Delete", pages)
  for i, field in fields:
    let place = gridCell(i, fieldColumns, fieldLines)
    let cells = place.columns(fieldWeights)
    result.addTarget(firstRowTarget + i, place)
    result.writeLeft(cells[0], field.name, style(small, softYellow))
    result.writeValue(cells[1], field.value, field.color, style(small, silver))

func wordsPage*(lettering: Lettering; title, subtitle: string; words: seq[WordRow];
                pages: Pages): Page =
  ## What can be chosen for a field.
  result = gridPage(lettering, title, subtitle,
                    tr("None", context = "nothing is chosen for a field"), pages)
  for i, word in words:
    let place = gridCell(i, wordColumns, wordLines)
    result.addTarget(firstRowTarget + i, place)
    result.writeValue(place, word.text, word.color, style(small, silver))
