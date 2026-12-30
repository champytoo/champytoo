## What the original draws, drawn again by ChampyToo and compared pixel by pixel.

import std/[options, random, sequtils, tables]
import helpers/[display_twins, match_days, menu_days, pairs, player, states, suites, watched_days,
                world_days]
import host/[addresses, computer, devices, drawing, original, page_display, processor]
import app/[graphics_programs, painter, pixel_canvas, player_input, sdl]
import original_saves/original_memory
import play/menus/menus
import ui/[areas, display, draw_commands, lettering, match_report, pictures, tactics]
import play/days/football_year except Player

# --- Canvas ---
# A canvas of pixels that counts what was painted on it, to tell what a test has tried.

type PlainCanvas* = ref object
  canvas: PixelCanvas
  counts*: CountTable[string] ## of the commands

proc newPlainCanvas*(fonts: GameFonts): PlainCanvas = PlainCanvas(canvas: newPixelCanvas(fonts))

func pictures*(canvas: PlainCanvas): array[Canvas, ref Picture] = canvas.canvas.pictures

func palette*(canvas: PlainCanvas): Palette = canvas.canvas.palette

proc describe(command: DrawCommand): string =
  ## The kind of a command, with what is special about it.
  result = $command.kind
  case command.kind
  of lineCommand:
    if command.pattern != wholeLine: result.add " with gaps"
  of textCommand:
    if command.leastRoom != 0: result.add " with room"
  of keepCommand, putBackCommand: result.add " " & $command.canvas
  of pictureCommand:
    result.add " " & $command.picture.area.width & "x" & $command.picture.area.height
  else: discard

proc carryOut*(canvas: PlainCanvas; command: DrawCommand) =
  canvas.counts.inc command.describe
  canvas.canvas.carryOut(command)

# --- Following ---
# Follow what the original draws while a player goes through its pages.

type Follower* = ref object
  player*: Player
  canvas*: PlainCanvas ## a copy of all that they get to see, in the original's pixels
  commands*: seq[DrawCommand] ## since somebody last emptied it
  twin*: Twin ## of the display of a world
  days: WorldDays ## of that world
  whim: Rand ## the same in each run

const wanderSeed = 1997

proc follow*(state: State): Follower =
  ## Somebody in this state, who has not done anything yet.
  let player = restore(state)
  let follower = Follower(player: player,
                          canvas: newPlainCanvas(player.computer.disk.game.readOriginalFonts),
                          whim: initRand(wanderSeed))
  let reporter = player.computer.followDrawing(proc (command: sink DrawCommand) =
    follower.canvas.carryOut(command)
    follower.commands.add command)
  reporter.reportEverything(player.computer)
  follower

proc watch(follower: Follower): Watch =
  watchWithTwin(proc (twin: Twin) =
    follower.twin = twin
    twin.onCommand = proc (command: sink DrawCommand) =
      follower.canvas.carryOut(command)
      follower.commands.add command)

proc follow(follower: Follower; days: WorldDays) =
  follower.days = days
  follower.canvas = newPlainCanvas(days.screen.disk.game.readOriginalFonts)

proc followWorld*(state: State): Follower =
  ## The same in the main menu of a world in this state, whose pages ChampyToo's own display draws.
  ## It begins with the next page.
  result = Follower(whim: initRand(wanderSeed))
  let menus = newMenuDays(state.makePath, watch = result.watch)
  result.follow(menus.days)
  result.player = menus.openMainMenu

proc followMatchDay*(): Follower =
  ## The same on the day of a person's first match. The page of their team is open.
  result = Follower(whim: initRand(wanderSeed))
  let days = newWatchedDays(mainMenu.makePath, watch = result.watch)
  result.follow(days)
  days.goTo(firstMatchDay)
  days.vary(healArsenal)
  let own = days.newMatchYear
  let ours = new Option[Player]
  days.walkStep("the matches", proc () = discard days.hosted.call(playMatchesAt, []),
                proc () = own.perform(matchesArePlayed),
                proc (pages: Pair) = ours[] = some(pages.ours))
  result.player = ours[].get

proc close*(follower: Follower) =
  if follower.twin == nil: follower.player.close else: follower.days.close

func safeControls(player: Player): seq[int] =
  ## The controls that do not let days go by.
  let numbers = player.controlNumbers
  let slow = if numbers == mainMenuControls: goOnControl
             elif firstShirtControl in numbers: doneControl
             else: -1
  numbers.filterIt(it != slow)

proc wander*(follower: Follower): int {.discardable.} =
  ## Press one of the controls, and return which.
  result = follower.whim.sample(follower.player.safeControls)
  follower.player.press(result)

# --- Every pixel ---
# Draw again what the original says it draws, and compare every pixel.

const
  blockHead = 6 ## width, height and depth, before the pixels
  spareMemory = 0x4F00000'u32 ## far into the heap, where the original has nothing
  pitchPage = [79, 83] ## the way to it from the choice of a team
  steps = 80

proc findDifference(copy, original: Picture): string =
  ## The first pixel that differs, or "".
  for i, color in original:
    if copy[i] != color:
      return $(i mod pictureWidth) & "," & $(i div pictureWidth) & " is " & $copy[i] & ", not " &
             $color
  ""

proc compare(follower: Follower; where: string) =
  ## The page and the screen have to be the same as the original's.
  let computer = follower.player.computer
  let original = new Picture
  checkpoint(where)
  computer.card.copyPicture(computer.memory, original[])
  require findDifference(follower.canvas.pictures[shownScreen][], original[]) == ""
  copyMem(addr original[], computer.memory.place(pagePixelsAt, sizeof(Picture)), sizeof(Picture))
  require findDifference(follower.canvas.pictures[hiddenPage][], original[]) == ""

proc press(follower: Follower; number: int) =
  follower.player.press(number)
  follower.compare("after control " & $number)

proc wander(state: State): PlainCanvas =
  ## Press all kinds of controls, one after another.
  let follower = follow(state)
  for step in 1 .. steps:
    let number = follower.wander
    follower.compare("step " & $step & ", control " & $number)
  follower.canvas

proc writeSpaced(): PlainCanvas =
  ## Call the routine for text as the page of team form does. At the start of a season that page is
  ## still empty.
  let follower = follow(mainMenu)
  let computer = follower.player.computer
  computer.memory.writeBytes(spareMemory, "WDLil\0")
  for (address, value) in [(penXAt, 100'i16), (penYAt, 200), (fontAt, 3), (leastRoomAt, 11)]:
    computer.memory.write(address, value)
  follower.player.perform(proc () = computer.call(drawTextAt, {eax: int(spareMemory)}))
  follower.compare("spaced text")
  follower.canvas

proc putChanged(): PlainCanvas =
  ## Keep a part of the page, change it where it is kept, and put it elsewhere.
  let follower = follow(mainMenu)
  let computer = follower.player.computer
  proc call(routine: Address; registers: array[4, (Register, int)]) =
    follower.player.perform(proc () = computer.call(routine, registers, int(spareMemory)))
    follower.compare("a kept part")
  call(keepPageAt, {eax: 10, edx: 20, ebx: 49, ecx: 39})
  call(putOnPageAt, {eax: 100, edx: 120, ebx: int(spareMemory), ecx: 3})
  computer.memory.write(spareMemory + blockHead, 129'u8)
  call(putOnPageAt, {eax: 200, edx: 220, ebx: int(spareMemory), ecx: 3})
  follower.canvas

suite "what the original draws":
  var counts: CountTable[string]

  test "is the same when drawn again, from the main menu":
    counts.merge(wander(mainMenu).counts)

  test "is the same from the choice of a team":
    counts.merge(wander(matchDay).counts)

  test "is the same with the picture of the pitch, which does not fill the screen":
    let follower = follow(matchDay)
    for number in pitchPage: follower.press(number)
    counts.merge(follower.canvas.counts)

  test "is the same for a text whose letters all have the same room":
    counts.merge(writeSpaced().counts)

  test "is the same when the original changes what it has kept":
    let commands = putChanged().counts
    check commands["putBackCommand hiddenPage"] == 1
    check commands["pictureCommand 40x20"] == 1

  test "is told without pixels where the screen looks as before":
    let follower = follow(mainMenu)
    follower.wander
    follower.commands.setLen(0)
    for _ in 1 .. steps div 2: follower.wander
    check not follower.commands.anyIt(it.kind == pictureCommand and it.canvas == shownScreen)

  test "was of every kind":
    for kind in ["fillCommand", "shadeCommand", "lineCommand", "lineCommand with gaps",
                 "textCommand", "textCommand with room", "keepCommand hiddenPage",
                 "keepCommand shownScreen", "putBackCommand hiddenPage",
                 "putBackCommand shownScreen", "pictureCommand 303x429"]:
      checkpoint(kind)
      check kind in counts

# --- The painter ---
# Paint what the original draws, without a graphics card, and compare it with its own pixels.

type
  Studio = object
    ## Somebody who plays, and a painter who paints what they get to see.
    renderer: Renderer
    painter: Painter
    painted: seq[DrawCommand]
    scale: int
    follower: Follower
    uncertain: seq[Area] ## where the painter means to differ
  Look = object
    ## The painted screen.
    scale: int
    pixels: seq[uint32]

const
  clicks = 60
  mostDifference = 8 ## of 256 levels: a shade is not exactly the original's darker color
  firstCommonColor = 128 ## those before are the photo's

proc newStudio(follower: Follower; scale: int): Studio =
  result = Studio(follower: follower, scale: scale)
  result.renderer = createSoftwareRenderer(createSurface(1, 1, PIXELFORMAT_ARGB8888))
  let fonts = result.follower.player.computer.disk.game.readOriginalFonts
  result.painter = newPainter(result.renderer, fonts, scale)

proc newStudio(state: State; scale: int): Studio = newStudio(follow(state), scale)

proc useScale(studio: var Studio; scale: int) =
  studio.scale = scale
  studio.painter.useScale(scale, studio.painted)

proc uncertainArea(line: DrawCommand): Area =
  ## Around a slanted line, whose edges the painter makes smooth.
  let (x, y) = (min(line.x, line.toX) - 1, min(line.y, line.toY) - 1)
  area(x, y, abs(line.x - line.toX) + 3, abs(line.y - line.toY) + 3)

proc paintNews(studio: var Studio) =
  ## Paint what the original has drawn since the last time.
  for command in studio.follower.commands:
    case command.kind
    of lineCommand:
      if command.x != command.toX and command.y != command.toY:
        studio.uncertain.add command.uncertainArea
    of pictureCommand:
      if command.picture.area.width == pictureWidth: studio.uncertain.setLen(0) # a new page
    of pointerCommand: studio.uncertain.add command.picture.area # which the window draws
    else: discard
  studio.painter.paint(studio.follower.commands)
  studio.painted.add studio.follower.commands
  studio.follower.commands.setLen(0)

proc look(studio: Studio): Look =
  ensure setRenderTarget(studio.renderer, studio.painter.screen)
  let surface = renderReadPixels(studio.renderer, nil)
  ensure surface != nil
  defer: destroySurface(surface)
  result = Look(scale: studio.scale)
  result.pixels.setLen(surface.pitch.int div sizeof(uint32) * pictureHeight * studio.scale)
  copyMem(addr result.pixels[0], surface.pixels, result.pixels.len * sizeof(uint32))

func pixel(look: Look; x, y, partX, partY: int): uint32 =
  ## One of the pixels that stand for one of the original's.
  look.pixels[(y * look.scale + partY) * pictureWidth * look.scale + x * look.scale + partX]

func isSharp(look: Look; x, y: int): bool =
  ## Do all pixels that stand for one of the original's have the same color?
  let first = look.pixel(x, y, 0, 0)
  for partY in 0 ..< look.scale:
    for partX in 0 ..< look.scale:
      if look.pixel(x, y, partX, partY) != first: return false
  true

func distance(one, other: uint32): int =
  ## How far apart two colors are, in the part that differs most.
  result = 0
  for shift in [0, 8, 16]:
    result = max(result, abs(int((one shr shift) and 0xFF) - int((other shr shift) and 0xFF)))

func has(area: Area; x, y: int): bool =
  x in area.x ..< area.x + area.width and y in area.y ..< area.y + area.height

func isUncertain(studio: Studio; x, y: int): bool =
  ## May this pixel differ? The first of a row may, for the original draws some lines one pixel
  ## beyond the right edge, which comes out there.
  if x == 0: return true
  for area in studio.uncertain:
    if area.has(x, y): return true
  false

func findDifference(studio: Studio; look: Look; withPhoto: bool): string =
  ## The first pixel that is not painted as the original draws it, or "".
  let canvas = studio.follower.canvas
  let middle = studio.scale div 2
  for i, index in canvas.pictures[shownScreen][]:
    let (x, y) = (i mod pictureWidth, i div pictureWidth)
    let isPhoto = index < firstCommonColor
    if isPhoto and not withPhoto: continue
    let color = look.pixel(x, y, middle, middle)
    let expected = canvas.palette[index].toPixel
    let isRight = distance(color, expected) < mostDifference and (isPhoto or look.isSharp(x, y))
    if not isRight and not studio.isUncertain(x, y):
      return $x & "," & $y & " is " & $color & ", not " & $expected
  ""

proc paintWalk(follower: Follower) =
  ## Go through many pages, and compare each. In the middle of a pixel that is painted as 3 by 3 a
  ## smoothed photo has the color of the original's.
  var studio = newStudio(follower, scale = 3)
  for step in 1 .. clicks:
    let number = studio.follower.wander
    studio.paintNews
    checkpoint("step " & $step & ", control " & $number)
    require studio.findDifference(studio.look, withPhoto = true) == ""

suite "the painter":
  test "paints as the original draws, from the main menu":
    paintWalk(follow(mainMenu))

  test "paints as the original draws, from the choice of a team":
    paintWalk(follow(matchDay))

  test "paints what ChampyToo's own display shows":
    paintWalk(followWorld(mainMenu))

  test "smooths photos":
    var studio = newStudio(mainMenu, scale = 3)
    studio.follower.wander
    studio.paintNews
    let look = studio.look
    let page = studio.follower.canvas.pictures[shownScreen]
    let photo = toSeq(0 ..< page[].len).filterIt(page[it] < firstCommonColor)
    let sharp = photo.countIt(look.isSharp(it mod pictureWidth, it div pictureWidth))
    check sharp < photo.len div 2

  test "keeps everything else sharp in another scale":
    var studio = newStudio(mainMenu, scale = 3)
    studio.follower.wander
    studio.paintNews
    for scale in [4, 2, 5, 3]:
      studio.useScale(scale)
      check studio.findDifference(studio.look, withPhoto = false) == ""
    studio.follower.wander
    studio.paintNews
    check studio.findDifference(studio.look, withPhoto = true) == ""

# --- The display ---
# ChampyToo's own display against the original's screen: the same pages have to have the same
# pixels, and the same clicks the same answers. `display_twins.nim` compares them whenever
# something happens.
#
# With COMPARE_DISPLAYS set, `player.nim` does that in all other tests too.

const
  wanderSteps = 30
  waits = 60 ## for the player during a match
  mostSteps = 1000 ## up to the end of a day
  lastPlayer = 45 ## on the page of ratings
  (somebody, somewhere) = (playerTarget + 2, placeTarget + 13)
  fastKey = uint16(' ')
  request = TextRequest(title: "A Title", prompt: "Please enter something", mostLetters: 8)

proc restoreTwin(state: State): (Player, Twin) =
  ## Somebody whose pages are compared, and what compares them.
  var twin: Twin
  let watch = watchWithTwin(proc (made: Twin) = twin = made)
  let player = restore(state, OriginalOptions(watch: watch))
  (player, twin)

proc openTactics(player: Player) =
  ## Open the page of tactics of the own team during a match.
  while not player.has(lastPlayer): player.wait
  for target in tacticsTargets:
    player.press(target)
    if player.isDraggable(somebody): return
    player.press(doneControl)

proc watchMatch(player: Player) =
  ## Look at everything about a match that was stopped, and let it go on.
  while not player.has(lastPlayer): player.wait
  for view in [homePlayersView, incidentsView, statisticsView, awayPlayersView]:
    player.press(ord(view))
  for target in tacticsTargets:
    player.press(target)
    if player.isDraggable(somebody): player.drag(somebody, somewhere)
    player.press(doneControl)
  let control = countTargets.a
  for number in [control, control + 1]:
    if player.has(number): player.press(number)
  player.press(doneControl)
  player.computer.input.pressKey(fastKey)
  for _ in 1 .. waits:
    if player.has(doneControl): player.press(doneControl) else: player.wait

proc finishMatches(player: Player) =
  ## Leave every page until all matches of the day are over.
  for _ in 1 .. mostSteps:
    if player.answer[].isSome: return
    if player.has(doneControl): player.press(doneControl) else: player.wait
  raise newException(CatchableError, "the matches do not end")

proc typeSomething(player: Player) =
  player.perform(proc () = discard player.computer.newHostDisplay.typeText(request))
  for letter in "Goal": player.computer.input.pressKey(uint16(letter))
  player.computer.input.pressKey(backspaceKey.toBios)
  player.typeText("x")

suite "both displays":
  test "show the same pages and give the same answers":
    for state in [mainMenu, severalManagers]:
      let follower = followWorld(state)
      for _ in 1 .. wanderSteps: follower.wander
      check follower.twin.pageCount >= wanderSteps
      follower.close

  test "drag the same players and show the same match":
    let follower = followMatchDay()
    follower.player.kickOff
    follower.player.watchMatch
    follower.player.finishMatches
    check follower.twin.pageCount > 20
    check follower.twin.changeCount > 100
    check follower.twin.noteCount > 0
    follower.close

  test "let a button look the same while it is held":
    for (menu, number) in [(1, 0), (2, doneControl), (3, 0)]:
      let follower = followWorld(mainMenu)
      follower.player.press(menu)
      follower.player.holdAt(number)
      follower.twin.compareHeld
      follower.close

  test "show the same outline of what is dragged":
    for place in [(635, 475), (2, 3)]:
      let follower = followMatchDay()
      follower.player.kickOff
      follower.player.openTactics
      follower.player.holdAt(somebody, (400, 300), place)
      follower.twin.compareDragged
      follower.close

  test "take the same text":
    let (player, twin) = restoreTwin(mainMenu)
    player.typeSomething
    check twin.changeCount == 6
    player.close
