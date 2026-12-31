## Put a page together from boxes, buttons and texts.

import std/[options, strutils, tables]
import ../sim/[calendar, clubs, lists]
import areas, colors, controls, languages, lettering, wording
export areas, colors, lettering
export controls.Turning, controls.Counter, controls.Counters, controls.Opening

type
  Picture* = enum
    ## The game's own pictures that a page can show.
    pitchPicture
  StrokeKind* = enum
    fillStroke, shadeStroke, lineStroke, textStroke, pictureStroke, keepStroke, putBackStroke
  Stroke* = object
    ## One thing to draw.
    color*: PaletteColor
    case kind*: StrokeKind
    of fillStroke, shadeStroke:
      area*: Area
    of lineStroke:
      x*, y*, toX*, toY*: int ## both ends are drawn
      isDashed*: bool
    of textStroke:
      textX*, textY*: int
      text*: string
      size*: TextSize
      leastRoom*: int ## no letter takes less
    of pictureStroke:
      picture*: Picture
      pictureX*, pictureY*: int
    of keepStroke, putBackStroke:
      part*: Area
      number*: int ## remember under it how a part looks, or show that again
  BoxColor* = object
    ## What a box is filled with.
    isGlass*: bool ## the photo can be seen through it
    color*: PaletteColor
  Target* = object
    ## An area that can be clicked.
    number*: int ## tells them apart
    area*: Area
    box*: Option[BoxColor]
    club*: Option[ClubId] ## whose page it opens
    player*: Option[PlayerId]
    manager*: Option[ManagerId]
    isDraggable*: bool
    isResting*: bool ## it counts only while something is dragged
    isHint*: bool ## to point at it is enough
    repeats*: bool ## as long as the button is held
    hasTwoWays*: bool ## back with its left half, and forward with its right one
    landing*: Option[Area] ## where that will be which is dropped on it, if not on all of it
    turnings*: set[Turning] ## of the pages, for which a controller has buttons
    sideways*: set[Turning] ## of the pages, for who goes left or right from the end of a row
    counters*: Option[Counters]
    amount*: Option[Amount]
      ## in the same row, with this one: a controller has buttons to press each from all of them
  Photo* = object
    ## What is behind a page. If nothing else is said, the photo of the page before stays.
    file*: string
    series*: string ## or the beginning of the names of several files, one of which chance takes
    count*: int ## how many files the series has
    isAny*: bool ## or any photo of the game
    isAlwaysShown*: bool ## a file also on the day of a match, when others do not replace the photo
  Page* = object
    lettering*: Lettering
    photo*: Photo
    strokes*: seq[Stroke] ## in the order to draw them
    targets*: seq[Target]
    opening*: Opening
    back*: Option[int]
      ## The number of the button that leads back and changes nothing, unless that is `Done`.
      ## `Cancel` has the same number as that, but the Enter key does not press it.
    isOnlyWatched*: bool ## Nothing can be clicked now, also not what was there before.
    endsProgram*: bool ## Does its `Done` do that? Then the Enter key does not press it.
  Style* = object
    ## How a text looks.
    size*: TextSize
    color*: PaletteColor
    shadow*: Option[PaletteColor]
    leastRoom*: int ## no letter takes less

const
  glass* = BoxColor(isGlass: true)
  glassEdges* = darkBlue
  titleArea* = area(0, 5, 640, 50)
  belowTitle* = 57 ## where small buttons and notes right below the title begin
  titleColors* = Colors(text: yellow, background: darkGreen)
  colorsOfNobody = Colors(text: softYellow, background: red) ## who has none of their own
  subtitleArea = area(0, 75, 640, 30)
  dateArea* = area(555, 0, 80, 18)
  (noteLeft*, noteRight*) = (5, 635) ## the edges from which notes go to the right or to the left
  noteMargin = 20 ## of its text, on both sides together
  noteHeight = 18
  farShadow = 4 ## of the largest letters
  arrowMargin = 6 ## above and below
  arrowWidth = 6
  arrowDistance = 4 ## from the sides of the button
  roomOfArrow* = arrowDistance + arrowWidth
  besideEdge = 2 ## between the edge of an area and a text that begins there
  anyPhoto* = Photo(isAny: true)

func newPage*(lettering: Lettering; photo = Photo()): Page =
  Page(lettering: lettering, photo: photo)

func box*(color: PaletteColor): BoxColor = BoxColor(color: color)

func style*(size: TextSize; color: PaletteColor): Style =
  ## A text right on the photo.
  Style(size: size, color: color, shadow: if color == black: none(int) else: some(black))

func spaced*(style: Style; leastRoom: int): Style =
  ## The same with letters of which none takes less room than this.
  result = style
  result.leastRoom = leastRoom

func onShade*(style: Style): Style =
  ## The same in an area of its own that is only dim.
  result = style
  if style.color != black: result.shadow = some(photoBlack)

func onBox*(style: Style; color: PaletteColor): Style =
  ## The same in a box of a color.
  result = style
  let steps = if style.size.shadow == farShadow: 1 else: 2
  result.shadow = if black in [style.color, color]: none(int) else: some(color.darken(steps))

func onBox*(style: Style; box: BoxColor): Style =
  if box.isGlass: style else: style.onBox(box.color)

func addLine*(page: var Page; x, y, toX, toY: int; color: PaletteColor; isDashed = false) =
  ## Draw a line, with both of its ends.
  page.strokes.add Stroke(kind: lineStroke, x: x, y: y, toX: toX, toY: toY, color: color,
                          isDashed: isDashed)

func addDashes*(page: var Page; x, y, toX: int; color: PaletteColor) =
  ## Draw a dashed line across.
  const dash = 4
  for start in countup(x, toX, 2 * dash):
    page.addLine(start, y, min(start + dash - 1, toX), y, color)

func addPicture*(page: var Page; picture: Picture; x, y: int) =
  page.strokes.add Stroke(kind: pictureStroke, picture: picture, pictureX: x, pictureY: y)

func addShade*(page: var Page; area: Area) =
  ## Dim a part of the photo, so that text can be read on it.
  page.strokes.add Stroke(kind: shadeStroke, area: area)

func addPanel*(page: var Page; area: Area) =
  ## Dim an area, with a little room to the next one.
  page.addShade(area(area.x, area.y, area.width - 1, area.height - 1))

func keep*(page: var Page; area: Area; number: int) =
  ## Remember under a number how an area looks now, for `putBack`.
  page.strokes.add Stroke(kind: keepStroke, part: area, number: number)

func putBack*(page: var Page; area: Area; number: int) =
  ## Let the area with this number look as it was remembered, to write something else on it.
  page.strokes.add Stroke(kind: putBackStroke, part: area, number: number)

func coveredByBox*(area: Area): Area = area(area.x, area.y, area.width + 1, area.height)
  ## All that a box in this area is drawn on, as the black line at its right edge is outside.

func addBox*(page: var Page; area: Area; box: BoxColor) =
  ## A raised box: black around it, light from the top left, and a shadow two pixels wide.
  let (left, top) = (area.x + 1, area.y + 1)
  let (right, bottom) = (area.x + area.width - 1, area.y + area.height - 2)
  let edges = if box.isGlass: glassEdges else: box.color
  let (light, shadow) = (edges.lighten(2), edges.darken(2))
  if box.isGlass: page.addShade(area.coveredByBox)
  else: page.strokes.add Stroke(kind: fillStroke, area: area(left, top, right - left + 1,
                                                       bottom - top + 1), color: box.color)
  page.addLine(left, bottom, left, top, light)
  page.addLine(left, top, right, top, light)
  page.addLine(right, top, right, bottom, shadow)
  page.addLine(right, bottom, left, bottom, shadow)
  page.addLine(right - 1, top + 1, right - 1, bottom - 1, shadow)
  page.addLine(right - 1, bottom - 1, left + 1, bottom - 1, shadow)
  page.addLine(left, area.y, right, area.y, black)
  page.addLine(right + 1, top, right + 1, bottom, black)
  page.addLine(right, bottom + 1, left, bottom + 1, black)
  page.addLine(area.x, bottom, area.x, top, black)

func addText(page: var Page; x, y: int; text: string; style: Style) =
  ## Write a text, with its shadow.
  if text == "": return
  let distance = style.size.shadow
  if style.shadow.isSome:
    page.strokes.add Stroke(kind: textStroke, textX: x + distance, textY: y + distance, text: text,
                            size: style.size, leastRoom: style.leastRoom, color: style.shadow.get)
  page.strokes.add Stroke(kind: textStroke, textX: x, textY: y, text: text, size: style.size,
                          leastRoom: style.leastRoom, color: style.color)

func fitting(page: Page; style: Style; texts: openArray[string]; width: int): Style =
  ## The same style, but with smaller letters if a translation needs them.
  result = style
  result.size = page.lettering.fittingSize(texts, style.size, width, style.leastRoom)

func writeLeft*(page: var Page; area: Area; text: string; style: Style) =
  ## Write at the left edge of an area.
  let style = page.fitting(style, [text], area.width)
  page.addText(area.x + besideEdge, style.size.rowStart(area.y, area.height, 0, 1),
               page.lettering.shorten(text, style.size, area.width, style.leastRoom), style)

func writeAt*(page: var Page; x, y: int; text: string; style: Style) =
  ## Write from a place on, which is the upper left corner of the capitals.
  page.addText(x, style.size.riseTo(y), text, style)

func writeRow*(page: var Page; area: Area; text: string; row, count: int; style: Style) =
  ## Write one of `count` rows, counted from 0, that are together in the middle of an area.
  let style = page.fitting(style, [text], area.width)
  let shown = page.lettering.shorten(text, style.size, area.width, style.leastRoom)
  let x = area.x + (area.width - page.lettering.width(shown, style.size, style.leastRoom)) div 2
  page.addText(x, style.size.rowStart(area.y, area.height, row, count), shown, style)

func writeCentered*(page: var Page; area: Area; texts: openArray[string]; style: Style) =
  ## Write one or more rows in the middle of an area.
  let style = page.fitting(style, texts, area.width)
  for row, text in texts: page.writeRow(area, text, row, texts.len, style)

func addTarget*(page: var Page; number: int; area: Area; player = none(PlayerId);
                club = none(ClubId)) =
  ## Let an area be clicked. It can lead to the page of a player or a club.
  page.targets.add Target(number: number, area: area, player: player, club: club)

func addButton*(page: var Page; area: Area; texts: openArray[string]; number: Option[int];
                style: Style; box: BoxColor; club = none(ClubId); player = none(PlayerId);
                repeats = false) =
  ## A box with one or two rows of text. Without a number it cannot be pressed now. It can open the
  ## page of a club or a player.
  page.addBox(area, box)
  page.writeCentered(area, texts, style.onBox(box))
  if number.isSome:
    page.targets.add Target(number: number.get, area: area, box: some(box), club: club,
                            player: player, repeats: repeats)

func addTextBox*(page: var Page; area: Area; text: string; style: Style; box: BoxColor) =
  ## A box with a text that is no button.
  page.addBox(area, box)
  page.writeCentered(area, [text], style.onBox(box))

func letTurn*(page: var Page; previous, next: Option[int]) =
  ## The targets with these numbers turn the pages of the screen, and no others.
  for target in page.targets.mitems:
    target.turnings = {}
    if some(target.number) == previous: target.turnings.incl toPreviousPage
    if some(target.number) == next: target.turnings.incl toNextPage

func letTurnSideways*(page: var Page; previous, next: Option[int]) =
  ## The same for who goes left from the first column of a list, or right from the last one.
  for target in page.targets.mitems:
    if some(target.number) == previous: target.sideways.incl toPreviousPage
    if some(target.number) == next: target.sideways.incl toNextPage

func letTurn*(page: var Page; previous, next: int) = page.letTurn(some(previous), some(next))
  ## The same. A number may belong to no target.

func letChange*(page: var Page; amount: Amount) =
  ## The buttons with these numbers change one amount, which is between them.
  for target in page.targets.mitems:
    if target.number in [amount.less, amount.more]: target.amount = some(amount)

func letCount*(page: var Page; counters: Counters) =
  ## The buttons with these numbers change two amounts side by side.
  for target in page.targets.mitems:
    if target.number in counters: target.counters = some(counters)
  page.letChange((counters[lessOfFirst], counters[moreOfFirst]))
  page.letChange((counters[lessOfSecond], counters[moreOfSecond]))

func refuseRepeats*(page: Page) =
  ## Raise an error if two targets have the same number, as only the last of them could be clicked.
  ## Tests do that with each page that is shown.
  var areas: Table[int, Area]
  for target in page.targets:
    if areas.hasKeyOrPut(target.number, target.area):
      raise newException(ValueError, "two targets have the number " & $target.number & ": " &
        $areas[target.number] & ", " & $target.area)

func isEntry*(target: Target): bool =
  ## Is it an entry of a list? Those have no boxes.
  target.box.isNone and not target.isHint and target.landing.isNone

func findOpening*(page: Page): Opening =
  ## Where to begin on the page. If it does not say so itself, as one with a `Done` does, that is
  ## the first entry of a list.
  result = page.opening
  if result.start.isSome: return
  for target in page.targets:
    if target.isEntry and not target.isResting:
      result.start = some(target.number)
      return

func addArrows*(page: var Page; area: Area; background: PaletteColor; lighter = 1) =
  ## Let each half of a button lead another way, and show that. The button has to be there already.
  ## The arrows are so many shades `lighter` than it, which has to be more on a dark one.
  let (top, bottom) = (area.y + arrowMargin, area.y + area.height - arrowMargin - 1)
  let middle = area.y + area.height div 2
  for i, color in [background.lighten(lighter), background.darken(2)]:
    let left = area.x + arrowDistance + i
    let right = area.x + area.width - 1 - arrowDistance - i
    page.addLine(left + arrowWidth, top, left, middle, color)
    page.addLine(left, middle, left + arrowWidth, bottom, color)
    page.addLine(right - arrowWidth, top, right, middle, color)
    page.addLine(right, middle, right - arrowWidth, bottom, color)
  for target in page.targets.mitems:
    if target.area == area: target.hasTwoWays = true

func splitRows*(text: string): array[2, string] =
  ## A text in two rows, at the space that is nearest to its middle, or where it has a line break.
  let ending = text.find('\n')
  if ending >= 0: return [text[0 ..< ending], text[ending + 1 .. ^1]]
  let half = text.len div 2
  for distance in 0 .. half:
    for place in [half - distance, half + distance]:
      if place < text.len and text[place] == ' ':
        return [text[0 ..< place], text[place + 1 .. ^1]]
  [text, ""]

func inRows*(text: string): seq[string] =
  ## The same for a button, on which a single word is in the middle.
  let rows = text.splitRows
  if rows[1] == "": @[rows[0]] else: @rows

func addTitle*(page: var Page; text: string; colors = titleColors; area = titleArea) =
  ## The broad band with the name of the page.
  page.opening.screen = text
  let colors = if colors == Colors(): colorsOfNobody else: colors
  page.addTextBox(area, text, style(title, colors.text), box(colors.background))

func addSubtitle*(page: var Page; text: string; raised = 0) =
  ## A second title below the band. It can be `raised`, if there is something else below it.
  page.opening.screen.add "/" & text
  var place = subtitleArea
  place.y -= raised
  page.writeCentered(place, [text], style(subtitle, white))

func addNote*(page: var Page; area: Area; text: string; background = lightGray) =
  ## A small box, such as those at the upper edge.
  page.addTextBox(area, text, style(tiny, black), box(background))

func fitNote*(lettering: Lettering; text: string; edge, y: int; toLeft = false;
              leastWidth = 0): Area =
  ## The area of a note that is as wide as its text needs, from an edge on.
  let width = max(leastWidth, lettering.width(text, tiny) + noteMargin)
  area(if toLeft: edge - width else: edge, y, width, noteHeight)

func addNote*(page: var Page; edge, y: int; text: string; toLeft = false;
              background = lightGray) =
  ## A note in such an area.
  page.addNote(page.lettering.fitNote(text, edge, y, toLeft), text, background)

func addDate*(page: var Page; weekday: Weekday; date: Date) =
  ## Today's date.
  page.addNote(dateArea, weekday.trName & " " & date.shortDate)

func addPageCount*(page: var Page; number, count: int) =
  ## Which one of several pages this is. If there is only one, nobody has to know.
  if count > 1:
    page.addNote(noteLeft, 0, tr("Page {number} of {count}", number = number, count = count))
