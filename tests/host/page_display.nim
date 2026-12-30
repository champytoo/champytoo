## Show ChampyToo's own pages through the original, as long as it is there.

import std/[options, sequtils, strutils, times]
import addresses, computer, devices, drawing, processor
import io/[records, texts]
import original_saves/[game_reader, original_memory]
import play/menus/menus
import sim/[games, lists]
import ui/[areas, competition_tables, display, fixtures, lettering, letters, notices, page,
           pictures, squad, typing]

export typing

# --- Photos ---
# Opening a page of the original on a photo.

type KeptPhoto* = distinct string ## the photo that was behind a page

func keepPhoto*(memory: OriginalMemory): KeptPhoto =
  ## Remember which photo is behind the pages now, for `bringBack`.
  KeptPhoto(memory.readText(currentPhotoAt))

proc bringBack*(memory: OriginalMemory; photo: KeptPhoto) =
  memory.writeBytes(currentPhotoAt, string(photo) & "\0")

proc openPage*(computer: Computer; photo: Photo) =
  ## Begin a new page.
  var place = textPlace
  if photo.isAny: computer.memory.writeBytes(place, "\0")
  elif photo.count > 0:
    let number = computer.call(drawNumberAt, {eax: photo.count}) + 1
    computer.memory.writeBytes(place, photo.series & $number & ".pcx\0")
  elif photo.file != "" and photo.isAlwaysShown:
    place = currentPhotoAt
    computer.memory.writeBytes(place, photo.file & "\0")
  elif photo.file != "": computer.memory.writeBytes(place, photo.file & "\0")
  else: place = currentPhotoAt
  computer.call(openPageAt, {eax: int(place)})

proc keepBehindPages*(memory: OriginalMemory; isKept: bool) =
  ## Let the photo that is there now stay, whatever pages choose for a club.
  memory.write(photoStaysAt, uint8(ord(isKept)))

proc chooseGround*(computer: Computer; club: ClubId) =
  ## Put the ground of a club behind the pages from now on, if there is a photo of it.
  let memory = computer.memory
  if memory.read(photoStaysAt, uint8) != 0: return
  for name in memory.readClub(club).groundPhotos:
    if computer.disk.findPath(name.encode).isSome:
      memory.bringBack(KeptPhoto(name.encode))
      return

# --- Messages ---
# What the original keeps for its pages with a message or with a question.

const
  oldPound = "œ"
    ## The sign of DOS, read as Windows does. Amounts have it that the original writes itself.
  colorsAt = [0xA3AF98'u32.listed, 0xA3AF96'u32.listed] ## of the next title: text and band

proc takeTitleColors(memory: OriginalMemory): Colors =
  ## The colors that the next title was to have. They are good for one title only.
  result = Colors(text: int(memory.read(colorsAt[0], int16)),
                  background: int(memory.read(colorsAt[1], int16)))
  memory.write(colorsAt[0], uint16(titleColors.text))
  memory.write(colorsAt[1], uint16(titleColors.background))

func date(memory: OriginalMemory; letter: Letter): Letter =
  ## The same with today's date.
  var game: Game
  memory.readFacts(game)
  result = letter
  (result.weekday, result.today) = (game.weekday, game.today)

func address*(memory: OriginalMemory; message: Message; answers: Answers): Letter =
  ## A message of ChampyToo with the name and the colors of the team or competition behind it.
  let sender = if not message.hasSender: none(Sender)
               elif message.competition.isSome:
                 some(memory.readCompetition(message.competition.get).senderOf)
               else: some(memory.readClub(message.team).senderOf)
  memory.date(message.address(answers, sender))

proc readLetter*(memory: OriginalMemory; heading, title, text: Address; isLine: bool;
                 answers: Answers): Letter =
  ## A message of the original.
  func read(place: Address): string = memory.readText(place).decode.replace(oldPound, "£")
  memory.date(Letter(heading: heading.read, colors: memory.takeTitleColors, title: title.read,
                     text: text.read, isLine: isLine, answers: answers))

# --- Text field ---
# The keys that the player types a text with.

const
  finishPage = 0x14EE0'u32 ## shows it on the screen, if it was not yet
  pointerShownAt = [0xADFE58'u32.listed, 0xADFE5A'u32.listed]
  pointerAt = [0xADFE5E'u32.listed, 0xADFE60'u32.listed]
  pressedButton = 0xF41E6'u32.listed
  pressedLast = 0xA4497C'u32.listed
  gaveUpTyping = 0xA44980'u32.listed ## with the Escape key
  (backspace, enter, escape, delete) = ('\b', '\r', '\e', '\x7F')

proc readTyping*(computer: Computer): Typing =
  ## Is the player typing, and what was the last letter?
  if computer.typed.isSome: typingOf(computer.typed.get) else: Typing()

proc followMouse(computer: Computer) =
  ## Move the pointer to where the mouse is now, and remember its button.
  let memory = computer.memory
  for i, place in pointerAt:
    if memory.read(place, int16) != memory.read(pointerShownAt[i], int16):
      computer.call(hidePointerAt, noRegisters)
      computer.call(showPointerAt, noRegisters)
      break
  let button = memory.read(pressedButton, uint16)
  if button != 0: memory.write(pressedLast, uint8(button))

proc askForKey*(computer: Computer; typed: string): TypedKey =
  ## Wait for a key that has a meaning for a text, of which so much is `typed`.
  computer.call(finishPage, noRegisters)
  computer.typed = some(typed)
  defer: computer.typed = none(string)
  while true:
    let key = char(computer.call(readKeyAt, {eax: 0}) and 0xFF)
    computer.followMouse
    case key
    of backspace, delete: return TypedKey(kind: takesLetter)
    of enter: return TypedKey(kind: accepts)
    of escape:
      computer.memory.write(gaveUpTyping, 1'u8)
      return TypedKey(kind: givesUp)
    elif key >= ' ': return TypedKey(kind: addsLetter, letter: ($key).decode)

# --- Page display ---
# Show ChampyToo's own pages through the original, as long as it is there.
#
# The original's routines draw them. So its memory holds the same page as if it were its own, and
# all that builds on it goes on working: the pointer, the next page, the original's pixels.

type HostDisplay = ref object of Display
  computer: Computer
  lastTime, daysPassed: Duration ## of the original's clock, which begins again at midnight

const
  filledBox = 3
  surfaceAt = 0xA47680'u32.listed
  dashes = 0xF0F0'u16
  unbroken = 0xFFFF'u16
  drawPitch = 0x16564'u32
  shading = 4'u16
  plain = 3'u16
  shadeColor = 64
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
  rightButtonNumber = 2'u8

proc fill(computer: Computer; area: Area; color: PaletteColor) =
  ## Fill a rectangle in the current mode.
  computer.memory.write(colorAt, uint16(color))
  computer.call(fillBoxAt, {eax: filledBox, edx: area.x, ebx: area.y,
                          ecx: area.x + area.width - 1},
                area.y + area.height - 1)

proc shade(computer: Computer; area: Area) =
  computer.memory.write(fillModeAt, shading)
  computer.fill(area, shadeColor)
  computer.memory.write(fillModeAt, plain)

proc write(computer: Computer; stroke: Stroke) =
  ## Write a text.
  computer.memory.writeBytes(textPlace, stroke.text.encode & "\0")
  computer.memory.write(colorAt, uint16(stroke.color))
  computer.memory.write(penXAt, int16(stroke.textX))
  computer.memory.write(penYAt, int16(stroke.textY))
  computer.memory.write(fontAt, uint16(ord(stroke.size) - 1))
  computer.memory.write(leastRoomAt, int16(stroke.leastRoom))
  computer.call(drawTextAt, {eax: int(textPlace)})
  computer.memory.write(leastRoomAt, 0'i16)

proc draw(computer: Computer; stroke: Stroke) =
  ## Carry out one stroke of a page.
  case stroke.kind
  of fillStroke: computer.fill(stroke.area, stroke.color)
  of shadeStroke: computer.shade(stroke.area)
  of lineStroke:
    if stroke.isDashed: computer.memory.write(linePatternAt, dashes)
    computer.call(drawLineAt, noRegisters, computer.memory.read(surfaceAt, int32).int, stroke.x,
                  stroke.y, stroke.toX, stroke.toY, stroke.color)
    computer.memory.write(linePatternAt, unbroken)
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
  page.refuseRepeats
  for stroke in page.strokes: computer.draw(stroke)
  for target in page.targets: computer.memory.addControl(target)

func withPrintButton*(page: Page): Page =
  ## The page as the original has it: a squad, the matches of a team and a table can be printed
  ## there, which ChampyToo leaves out.
  func has(target: int; word: string): bool =
    ## A button with this number, and one that says this.
    page.targets.anyIt(it.number == target) and
      page.strokes.anyIt(it.kind == textStroke and it.text == word)
  result = page
  if has(ord(topicButton), "Info"):
    result.addButton(area(0, 0, 71, 21), ["Print"], some(ord(tablesButton) + 1),
                     style(tiny, white), box(gray))
  elif not page.targets.anyIt(it.number == 0) and # as in the menus, which have such words too
      (has(ord(wholeSeasonButton), "Calendar") or has(nextTableTarget, "Table")):
    result.addButton(area(0, 57, 71, 21), ["Print"], some(0), style(tiny, white), box(gray))

method show(display: HostDisplay; page: Page) =
  ## A button that is still held from the page before counts no more, or it would click here too.
  let page = page.withPrintButton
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
  let number = display.computer.call(askControlAt, noRegisters) and 0xFFFF
  if number == nothing: none(int) else: some(int(number))

method ask(display: HostDisplay; ignored = none(int)): int =
  result = nothing
  while result == nothing or some(result) == ignored:
    result = display.computer.call(askControlAt, noRegisters) and 0xFFFF

method time(display: HostDisplay): Duration =
  let now = initDuration(milliseconds = display.computer.call(readTimeAt, noRegisters))
  if now < display.lastTime: display.daysPassed += initDuration(days = 1)
  display.lastTime = now
  now + display.daysPassed

method askFor(display: HostDisplay; patience: Option[Duration]): Option[int] =
  ## Looks at the time exactly as often as the original: it seeds its random numbers by that.
  let start = display.time
  while true:
    let number = int(display.computer.call(askControlAt, noRegisters)) and 0xFFFF
    let isTooLate = patience.isSome and display.time - start >= patience.get
    if number != nothing: return some(number)
    if isTooLate: break
  none(int)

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

method isPressed(display: HostDisplay): bool = display.computer.isTrue(isButtonDownAt)

method pressedKey(display: HostDisplay): Option[char] =
  let key = display.computer.call(readKeyAt, {eax: 0}) and 0xFF
  if key == 0: none(char) else: some(char(key))

method letPass(display: HostDisplay; time: Duration) =
  let start = display.time
  while display.time - start < time: discard

method waitForRelease(display: HostDisplay) =
  ## The page has to be there meanwhile.
  display.finish
  while display.computer.isTrue(isButtonDownAt): discard

method address(display: HostDisplay; message: Message; answers: Answers): Letter =
  display.computer.memory.address(message, answers)

method isTold(display: HostDisplay; message: Message): bool =
  message.heading != "" or display.computer.memory.read(isSilentAt, uint8) == 0

method askForKey(display: HostDisplay; typed: string): TypedKey =
  display.computer.askForKey(typed)

proc newHostDisplay*(computer: Computer): Display =
  ## A display that the original draws.
  result = HostDisplay(computer: computer, lettering: computer.disk.game.readOriginalFonts.measure)
  result.settings.preferences = {} # The original has none of them.
  if computer.watch != nil: result = computer.watch(computer, result)

proc showMessage*(computer: Computer; message: Message) =
  ## Show a message where no display is at hand.
  computer.newHostDisplay.tell(message)

proc showBusy*(computer: Computer; message: Message) =
  ## Show what is being done, and go on at once.
  computer.newHostDisplay.showBusy(message)

# --- Message bridge ---
# The pages with a message or a question, in the place of the original's.

const
  messageAt* = 0x154A4'u32 ## heading, title, text, and which answers there are
  lineAt* = 0x156F4'u32 ## the same with the text as a single line

proc show(computer: Computer; display: Display; registers: Registers; isLine: bool): int =
  ## Show what a routine of the original has to say. With a negative number of answers, the routine
  ## waits for the player by itself.
  let number = int(cast[int8](registers[ecx] and 0xFF))
  let letter = computer.memory.readLetter(registers[eax], registers[edx], registers[ebx], isLine,
                                          abs(number).meaning(Answers))
  if number >= 0: return display.open(Photo(), letter)
  display.show(display.lettering.messagePage(Photo(), letter))
  0

proc showMessages*(computer: Computer; display: Display) =
  ## Take over the pages with a message, for what is still the original's.
  proc takeOver(listing: Address; isLine: bool) =
    computer.standInFor(listing, proc (computer: Computer; registers: Registers): int32 =
      int32(computer.show(display, registers, isLine)))
  takeOver(messageAt, isLine = false)
  takeOver(lineAt, isLine = true)

# --- Typing bridge ---
# The page to type a text on, in the place of the original's.
#
# ChampyToo's pages do not come through here, but a saved game can be in the middle of one of the
# original's that asks for a name.

const typingAt* = 0x1482C'u32 ## title, prompt, most letters, and on the stack what is there

proc showTyping*(computer: Computer; display: Display) =
  ## Take over the typing of texts. Whether it was given up is noted with the key.
  computer.standInFor(typingAt, stackArguments = 1, standIn = proc (computer: Computer;
                                                                   registers: Registers): int32 =
    let memory = computer.memory
    let given = memory.read(computer.processor[esp] + 4, Address)
    let request = TextRequest(title: memory.readText(registers[eax]).decode,
                              prompt: memory.readText(registers[edx]).decode,
                              mostLetters: int(registers[ebx] and 0xFF),
                              text: memory.readText(given).decode)
    let text = display.typeText(request, memory.readGame).text
    memory.writeBytes(messagePlace, text.encode & "\0")
    int32(messagePlace))
