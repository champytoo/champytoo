## Longer texts, in rows as wide as an area.

import std/strutils
import languages, page

type TextRow = object
  words: seq[string]
  isStretched: bool ## to the whole width, as all rows but the last one of a paragraph

const paragraphMark = '>' ## before a word that begins a new one

func splitWords(text: string): seq[string] =
  ## The words. A question mark stays in the row of the word before it.
  result = @[]
  for word in text.split(' '):
    if result.len > 0 and word.startsWith('?'): result[^1].add " " & word
    else: result.add word

func splitParagraphs(text: string): seq[seq[string]] =
  result.add @[]
  for word in text.splitWords:
    if word.startsWith(paragraphMark): result.add @[word[1 .. ^1]]
    else: result[^1].add word

func breakRows(lettering: Lettering; words: seq[string]; size: TextSize; width: int): seq[TextRow] =
  ## Share words among rows, as many as fit in each.
  let space = lettering.width(" ", size)
  var used = 0
  result = @[]
  for word in words:
    let needed = lettering.width(word, size)
    if result.len > 0 and used + space + needed <= width:
      result[^1].words.add word
      used += space + needed
    else:
      if result.len > 0: result[^1].isStretched = true
      result.add TextRow(words: @[word])
      used = needed

func addRow(page: var Page; x, y, width: int; row: TextRow; style: Style) =
  let lettering = page.lettering
  let used = lettering.width(row.words.join(" "), style.size)
  var space = lettering.width(" ", style.size)
  if row.isStretched and row.words.len > 1: space += (width - used) div (row.words.len - 1)
  var left = x
  for word in row.words:
    page.writeAt(left, y, word, style)
    left += lettering.width(word, style.size) + space

func breakRows(lettering: Lettering; text: string; size: TextSize; width: int): seq[TextRow] =
  ## All rows of a text.
  result = @[]
  for paragraph in text.splitParagraphs: result.add lettering.breakRows(paragraph, size, width)

func addParagraphs*(page: var Page; area: Area; text: string; style: Style;
                    mostRows = int.high): int {.discardable.} =
  ## Write a text whose paragraphs begin with `>`. The height of the area is that of one row.
  ## Returns how many rows there are. A translation that needs too many gets smaller letters.
  var style = style
  var rows = page.lettering.breakRows(text, style.size, area.width)
  while isTranslated() and rows.len > mostRows and style.size > low(TextSize):
    dec style.size
    rows = page.lettering.breakRows(text, style.size, area.width)
  for i, row in rows: page.addRow(area.x, area.y + i * area.height, area.width, row, style)
  rows.len
