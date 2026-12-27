## A page with a few large buttons to go on from.

import std/options
import ../sim/calendar
import bars, page

type MenuItem* = object
  text*: string
  number*: int ## of its target

const
  space = 4 ## between buttons
  pageWidth = 640
  middle = 270 ## of the rows, from the top
  buttonWidth = 130
  tallButton = 110
  lowButton = 80 ## when there are more than two rows

  # How many buttons each row has, by how many there are.
  rows = [@[1], @[2], @[2, 1], @[2, 2], @[3, 2], @[3, 3], @[4, 3], @[4, 4], @[3, 3, 3],
          @[3, 4, 3], @[4, 4, 3], @[4, 4, 4]]

func span(size, count: int): int =
  ## How much room buttons in a row take, with the space between them.
  count * (size + space) - space

func addLargeButtons*(page: var Page; items: seq[MenuItem]) =
  ## The buttons in the middle of the page.
  let counts = rows[items.len - 1]
  let height = if counts.len > 2: lowButton else: tallButton
  let top = middle - span(height, counts.len) div 2
  var shown = 0
  for row, count in counts:
    let left = (pageWidth - span(buttonWidth, count)) div 2
    for column in 0 ..< count:
      let item = items[shown]
      let texts = item.text.splitRows
      page.addButton(area(left + column * (buttonWidth + space), top + row * (height + space),
                          buttonWidth, height),
                     (if texts[1] == "": texts[0 .. 0] else: texts[0 .. 1]), some(item.number),
                     style(large, silver), glass)
      inc shown

func menuPage*(lettering: Lettering; title: string; items: seq[MenuItem]; today: Option[Date];
               weekday: Weekday): Page =
  ## The whole page.
  result = newPage(lettering)
  result.addTitle(title)
  result.addSubtitle("Please Select")
  if today.isSome: result.addDate(weekday, today.get)
  result.addLargeButtons(items)
  result.addDone
