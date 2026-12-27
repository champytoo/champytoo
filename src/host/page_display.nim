## Show the port's own pages through the original, as long as it is there.
##
## The original's routines draw them. So its memory holds the same page as if it were its own, and
## all that builds on it goes on working: the pointer, the next page, the original's pixels.

import std/[options, strutils, times]
import ../io/[fonts, texts]
import ../sim/lists
import ../ui/[bars, display, letters, page]
import computer, controls, disk, game_fonts, guest_memory, layout, messages, photos, processor,
    text_field

type HostDisplay = ref object of Display
  computer: Computer

const
  pressedButton = 0xF41E6'u32.listed
  fillBox = 0x18C7C'u32
  filledBox = 3
  drawLine = 0xBD728'u32
  surfaceAt = 0xA47680'u32.listed
  linePattern = 0xF6C48'u32.listed ## sixteen pixels; those of a 0 are left out
  dashes = 0xF0F0'u16
  wholeLine = 0xFFFF'u16
  drawText = 0x1A68C'u32
  askControl = 0x13CE0'u32
  drawPitch = 0x16564'u32
  colorAt = 0xADFE5C'u32.listed
  penX = 0xADFE62'u32.listed
  penY = 0xADFE64'u32.listed
  fontAt = 0xF41E4'u32.listed
  isSilentAt = 0xA4495F'u32.listed ## no news of teams and competitions; only tests ever want that
  leastRoomAt = 0xADFE52'u32.listed ## no letter takes less; only one page changes it
  fillMode = 0xF41E2'u32.listed
  shading = 4'u16
  plain = 3'u16
  shadeColor = 64
  readTime = 0x1E404'u32 ## in milliseconds
  finishPage = 0x14EE0'u32 ## copies it to the screen
  isButtonDown = 0x1367C'u32
  hasKey = 0xBE2B2'u32
  readKey = 0x139E8'u32
  nothing = 0xFFFF ## what the routine returns if nothing was clicked
  outside = 0xFFFE ## and if something was dropped where no control is
  showPart = 0x17970'u32 ## copies it from the hidden page to the screen
  keepPart = 0x1AED4'u32 ## remembers it, up to its right and bottom edge
  putPartBack = 0x1AFD4'u32
  keptParts = 0x8BC9F0'u32.listed ## where the picture of each is, and its edges
  keptPartSize = 12
  giveBackMemory = 0xBE1D1'u32
  stopControls = 0x13C7C'u32
  restartControls = 0x13CAC'u32
  clickedHalf = 0xA4497E'u32.listed
  leftHalf = 1'u8
  pressedLast = 0xA4497C'u32.listed ## which button
  rightButtonNumber = 2'u8

proc fill(computer: Computer; area: Area; color: PaletteColor) =
  ## Fill a rectangle in the current mode.
  computer.memory.write(colorAt, uint16(color))
  computer.call(fillBox, {eax: filledBox, edx: area.x, ebx: area.y,
                          ecx: area.x + area.width - 1},
                area.y + area.height - 1)

proc shade(computer: Computer; area: Area) =
  computer.memory.write(fillMode, shading)
  computer.fill(area, shadeColor)
  computer.memory.write(fillMode, plain)

proc write(computer: Computer; stroke: Stroke) =
  ## Write a text.
  computer.memory.writeBytes(textPlace, stroke.text.encode & "\0")
  computer.memory.write(colorAt, uint16(stroke.color))
  computer.memory.write(penX, int16(stroke.textX))
  computer.memory.write(penY, int16(stroke.textY))
  computer.memory.write(fontAt, uint16(ord(stroke.size) - 1))
  computer.memory.write(leastRoomAt, int16(stroke.leastRoom))
  computer.call(drawText, {eax: int(textPlace)})
  computer.memory.write(leastRoomAt, 0'i16)

proc draw(computer: Computer; stroke: Stroke) =
  ## Carry out one stroke of a page.
  case stroke.kind
  of fillStroke: computer.fill(stroke.area, stroke.color)
  of shadeStroke: computer.shade(stroke.area)
  of lineStroke:
    if stroke.isDashed: computer.memory.write(linePattern, dashes)
    computer.call(drawLine, noRegisters, computer.memory.read(surfaceAt, int32).int, stroke.x,
                  stroke.y, stroke.toX, stroke.toY, stroke.color)
    computer.memory.write(linePattern, wholeLine)
  of textStroke: computer.write(stroke)
  of pictureStroke:
    let routine = case stroke.picture
      of pitchPicture: drawPitch
    computer.call(routine, {eax: stroke.pictureX, edx: stroke.pictureY})
  of keepStroke:
    computer.call(keepPart, {eax: stroke.part.x, edx: stroke.part.y,
                             ebx: stroke.part.x + stroke.part.width - 1,
                             ecx: stroke.part.y + stroke.part.height - 1},
                  stroke.number)
  of putBackStroke: computer.call(putPartBack, {eax: stroke.number})

proc add(computer: Computer; page: Page) =
  ## Draw what is on the page, and let its targets be clicked.
  for stroke in page.strokes: computer.draw(stroke)
  for target in page.targets: computer.memory.addControl(target)

method show(display: HostDisplay; page: Page) =
  ## A button that is still held from the page before counts no more, or it would click here too.
  display.computer.openPage(page.photo)
  display.computer.memory.write(pressedButton, 0'u16)
  display.computer.add(page)

proc show(computer: Computer; area: Area) =
  ## Show what was drawn there. Texts, and what is put back, the original shows by itself.
  computer.call(showPart, {eax: area.x, edx: area.y, ebx: area.width, ecx: area.height}, 1)

method change(display: HostDisplay; page: Page) =
  ## A box has an edge around it.
  let computer = display.computer
  computer.add(page)
  for target in page.targets: computer.show(target.area)
  for stroke in page.strokes:
    if stroke.kind == fillStroke: computer.show(stroke.area.inside(-1))

method addNote(display: HostDisplay; page: Page; area: Area) =
  display.computer.add(page)
  display.computer.show(area)

method forget(display: HostDisplay; number: int) =
  let memory = display.computer.memory
  let place = keptParts + Address(number * keptPartSize)
  let picture = memory.read(place, Address)
  if picture != 0: display.computer.call(giveBackMemory, {eax: int(picture)})
  memory.writeBytes(place, '\0'.repeat(keptPartSize))

method look(display: HostDisplay): Option[int] =
  let number = display.computer.call(askControl, noRegisters) and 0xFFFF
  if number == nothing: none(int) else: some(int(number))

method ask(display: HostDisplay; ignored = none(int)): int =
  result = nothing
  while result == nothing or some(result) == ignored:
    result = display.computer.call(askControl, noRegisters) and 0xFFFF

method askFor(display: HostDisplay; patience: Option[Duration]): Option[int] =
  ## Looks at the time exactly as often as the original: it seeds its random numbers by that.
  let computer = display.computer
  let start = computer.call(readTime, noRegisters)
  while true:
    let number = int(computer.call(askControl, noRegisters)) and 0xFFFF
    let isTooLate = patience.isSome and
      computer.call(readTime, noRegisters) - start >= patience.get.inMilliseconds
    if number != nothing: return some(number)
    if isTooLate: return none(int)

method askWhereDropped(display: HostDisplay; ranges: DragRanges): Option[int] =
  let computer = display.computer
  proc switch(routine: Address; range: Slice[int]) =
    if range.len > 0: computer.call(routine, {eax: range.a, edx: range.b})
  switch(stopControls, ranges.stopped)
  switch(restartControls, ranges.woken)
  let number = display.ask
  switch(restartControls, ranges.stopped)
  switch(stopControls, ranges.woken)
  if number == outside: none(int) else: some(number)

method isDraggable(display: HostDisplay; number: int): bool =
  display.computer.memory.isDraggable(number)

method letPlayersOpen(display: HostDisplay; canOpen: bool) =
  display.computer.memory.write(opensPlayers, uint16(canOpen))

method letClubsOpen(display: HostDisplay; canOpen: bool) =
  display.computer.memory.write(opensClubs, uint16(canOpen))

method wasRightButton(display: HostDisplay): bool =
  display.computer.memory.read(pressedLast, uint8) == rightButtonNumber

method wasLeftHalf(display: HostDisplay): bool =
  display.computer.memory.read(clickedHalf, uint8) == leftHalf

proc isTrue(computer: Computer; routine: Address): bool =
  (computer.call(routine, noRegisters) and 0xFFFF) != 0

method finish(display: HostDisplay) = display.computer.call(finishPage, noRegisters)

method isPressed(display: HostDisplay): bool = display.computer.isTrue(isButtonDown)

method pressedKey(display: HostDisplay): Option[char] =
  let key = display.computer.call(readKey, {eax: 0}) and 0xFF
  if key == 0: none(char) else: some(char(key))

method time(display: HostDisplay): Duration =
  initDuration(milliseconds = display.computer.call(readTime, noRegisters))

method letPass(display: HostDisplay; time: Duration) =
  let start = display.time
  while display.time - start < time: discard

method waitForRelease(display: HostDisplay) =
  ## The page has to be there meanwhile.
  display.finish
  while display.computer.isTrue(isButtonDown): discard

proc open*(display: Display; photo: Photo; letter: Letter): int =
  ## Show a message. If it wants an answer, return the number of the target that was clicked.
  display.show(display.lettering.messagePage(photo, letter))
  case letter.answers
  of pleaseWait: int(HostDisplay(display).computer.call(finishPage, noRegisters))
  of readIt, yesOrNo: display.ask

proc open(display: HostDisplay; message: Message; answers: Answers): int {.discardable.} =
  ## Show a message. If a button leads from there to something else, it is shown again afterwards.
  const elsewhere = 2
  let letter = display.computer.memory.address(message, answers)
  if message.player.isNone and message.squad.isNone: return display.open(message.photo, letter)
  result = elsewhere
  while result == elsewhere:
    var page = display.lettering.messagePage(message.photo, letter)
    if message.player.isSome: page.addFactfile(elsewhere, message.player.get)
    else: page.addSquad(elsewhere, message.squad.get)
    display.show(page)
    result = display.ask

method askAbout(display: HostDisplay; message: Message; buttons: Page): int =
  var page = display.lettering.messagePage(message.photo,
                                           display.computer.memory.address(message, readIt))
  page.strokes.add buttons.strokes
  page.targets.add buttons.targets
  display.show(page)
  display.ask

method tell(display: HostDisplay; message: Message) =
  let isSilent = display.computer.memory.read(isSilentAt, uint8) != 0
  if message.heading != "" or not isSilent: display.open(message, readIt)

method showBusy(display: HostDisplay; message: Message) = display.open(message, pleaseWait)

method confirm(display: HostDisplay; message: Message): bool =
  display.open(message, yesOrNo).isYes

method askForKey(display: HostDisplay; typed: string): TypedKey =
  display.computer.askForKey(typed)

method showPhoto(display: HostDisplay; photo: Photo; longest: Duration) =
  let computer = display.computer
  computer.openPage(photo)
  computer.call(finishPage, noRegisters)
  let start = computer.call(readTime, noRegisters)
  while not computer.isTrue(isButtonDown) and not computer.isTrue(hasKey):
    if computer.call(readTime, noRegisters) - start >= longest.inMilliseconds: return

proc readLettering*(disk: Disk): Lettering =
  ## How wide the letters of the game's fonts are.
  for size, font in disk.readGameFonts:
    for letter, character in font.characters: result[size][letter] = character.width

proc newHostDisplay*(computer: Computer): Display =
  ## A display that the original draws.
  HostDisplay(computer: computer, lettering: computer.disk.readLettering)

proc showMessage*(computer: Computer; message: Message) =
  ## Show a message where no display is at hand.
  computer.newHostDisplay.tell(message)

proc showBusy*(computer: Computer; message: Message) =
  ## Show what is being done, and go on at once.
  computer.newHostDisplay.showBusy(message)

proc askAbout*(computer: Computer; player: PlayerId; question: Message): bool =
  ## Ask a question about a player, whose page can be seen before the answer. True for yes.
  var whole = question
  whole.player = some(player)
  computer.newHostDisplay.confirm(whole)
