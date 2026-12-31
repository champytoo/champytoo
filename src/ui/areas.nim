## Rectangles of the page, and how to share them among columns or rows.

type
  Area* = object
    x*, y*, width*, height*: int
  Stretch* = object
    ## A part of a line, across or down.
    start*, size*: int

func area*(x, y, width, height: int): Area = Area(x: x, y: y, width: width, height: height)

func area*(across, down: Stretch): Area =
  Area(x: across.start, y: down.start, width: across.size, height: down.size)

func across*(area: Area): Stretch = Stretch(start: area.x, size: area.width)

func down*(area: Area): Stretch = Stretch(start: area.y, size: area.height)

func inside*(area: Area; margin: int): Area =
  ## The area without a margin all around.
  area(area.x + margin, area.y + margin, area.width - 2 * margin, area.height - 2 * margin)

func split*(stretch: Stretch; weights: openArray[int]): seq[Stretch] =
  ## Parts as large as their weights. Pixels that are left over go to the first parts, one each, but
  ## none to a part without weight.
  var total = 0
  for weight in weights: total += weight
  var unused = stretch.size
  for weight in weights: unused -= stretch.size * weight div total
  var start = stretch.start
  result = @[]
  for weight in weights:
    var size = stretch.size * weight div total
    if unused > 0 and size > 0:
      inc size
      dec unused
    result.add Stretch(start: start, size: size)
    start += size

func split*(stretch: Stretch; count: int): seq[Stretch] =
  ## The same with `count` equal parts.
  var weights = newSeq[int](count)
  for weight in weights.mitems: weight = 1
  stretch.split(weights)

func columns*(area: Area; weights: openArray[int]): seq[Area] =
  ## The area in columns as wide as their weights.
  result = @[]
  for part in area.across.split(weights): result.add area(part, area.down)

func columns*(area: Area; count: int): seq[Area] =
  result = @[]
  for part in area.across.split(count): result.add area(part, area.down)

func rows*(area: Area; count: int): seq[Area] =
  result = @[]
  for part in area.down.split(count): result.add area(area.across, part)

func shiftedRows*(area: Area; count: int): seq[Area] =
  ## So many rows, with half a row free above them and half a row below.
  let rows = area.rows(count + 1)
  result = @[]
  for row in rows[0 ..< count]:
    result.add area(row.x, row.y + rows[0].height div 2, row.width, row.height)

func upTo*(first, last: Area): Area =
  ## A cell of a row together with all up to another one.
  area(first.x, first.y, last.x + last.width - first.x, first.height)

func middle*(area: Area): tuple[x, y: int] =
  (area.x + area.width div 2, area.y + area.height div 2)

func isOnLeft*(area: Area; x: int): bool = x <= area.x + area.width div 2
  ## Is this on the left half?

func covers*(area: Area; x, y: int): bool =
  x in area.x ..< area.x + area.width and y in area.y ..< area.y + area.height
