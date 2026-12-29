## A box that explains what the pointer is on.

import page, paragraphs

const
  room = area(20, 80, 601, 341)
  roomWeights = [1, 5, 1]
  rowCount = 5
  behindHint = 0 ## what the hint covers is remembered under this number
  rowHeight = 15
  mostRows = 3 ## below the title

func hintArea(): Area = area(room.columns(roomWeights)[1].across, room.down.split(rowCount)[2])

func hintPage*(lettering: Lettering; title, text: string; isFirst: bool): Page =
  ## Show a hint. What the first one covers comes back at the end.
  let area = hintArea()
  result = newPage(lettering)
  if isFirst: result.keep(area, behindHint)
  result.addBox(area, box(gray))
  let row = area(area.x + 10, area.y + 10, area.width - 20, rowHeight)
  result.writeAt(row.x, row.y, title, style(small, softYellow))
  result.addParagraphs(area(row.x, row.y + rowHeight, row.width, rowHeight), text,
                       style(small, white), mostRows)

func endOfHint*(lettering: Lettering): Page =
  ## As in the original, the black line at the right edge of the box stays.
  result = newPage(lettering)
  result.putBack(hintArea(), behindHint)
