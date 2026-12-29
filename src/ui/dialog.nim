## The large dim area in the middle of a page on which people agree about something: a text, and
## below it rows, for example of amounts to choose.

import page, paragraphs

type Dialog* = object
  area*: Area
  rowCount*: int

const
  wordsArea = area(30, 130, 580, 23) ## of the first row
  wordsStyle* = style(large, silver)

func row*(dialog: Dialog; number: int): Area =
  ## One of its rows. The first ones are below the text.
  dialog.area.inside(2).rows(dialog.rowCount)[number]

func addDialog*(page: var Page; dialog: Dialog; text: string; style = wordsStyle;
                mostRows = int.high): int =
  ## Dim the area and write the text. Returns the number of the first free row.
  page.addShade(dialog.area)
  page.addParagraphs(wordsArea, text, style, mostRows)
