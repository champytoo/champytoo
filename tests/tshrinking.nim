## How the picture gets to the screen: smaller without losing light, and with the look of a CRT.
##
## Needs nothing of the original.

import std/[math, sequtils]
import helpers/suites
import app/[graphics_programs, monitor, sdl]
import ui/[pictures, preferences]

# --- Smaller pictures ---
# A picture that is shown smaller keeps its light. Without a window, but with a graphics card.

type Bright = tuple[red, green, blue: uint8]

const
  (paintedWidth, paintedHeight) = (1280, 960)
  (shownWidth, shownHeight) = (1067, 800) # on a Steam Deck
  letters: Bright = (220, 100, 30)

func light(value: uint8): float =
  ## How much light a stored number stands for.
  let share = float(value) / 255
  if share <= 0.04045: share / 12.92 else: pow((share + 0.055) / 1.055, 2.4)

proc paintStripes(renderer: Renderer): Texture =
  ## Black, with a bright line in every fourth place on the left, and all bright on the right.
  result = newTexture(renderer, paintedWidth, paintedHeight, TEXTUREACCESS_TARGET)
  ensure setRenderTarget(renderer, result)
  ensure setRenderDrawColor(renderer, 0, 0, 0, uint8.high)
  ensure renderClear(renderer)
  ensure setRenderDrawColor(renderer, letters.red, letters.green, letters.blue, uint8.high)
  for y in countup(0, paintedHeight - 1, 8):
    let line = FRect(x: 0, y: cfloat(y), w: paintedWidth / 2, h: 2)
    ensure renderFillRect(renderer, addr line)
  let box = FRect(x: paintedWidth / 2, y: 0, w: paintedWidth / 2, h: cfloat(paintedHeight))
  ensure renderFillRect(renderer, addr box)

proc shrink(renderer: Renderer; strength: Strength): tuple[light: float; box: Bright] =
  ## The red light of the lines and the color of the box when they are shown smaller.
  let picture = renderer.paintStripes
  let shown = newTexture(renderer, shownWidth, shownHeight, TEXTUREACCESS_TARGET)
  ensure setRenderTarget(renderer, shown)
  var shrinker = newShrinker(renderer, strength)
  shrinker.draw(picture)
  let surface = renderReadPixels(renderer, nil)
  ensure surface != nil
  var color: Bright
  var alpha: uint8
  for y in 0 ..< shownHeight:
    ensure readSurfacePixel(surface, 100, cint(y), color.red, color.green, color.blue, alpha)
    result.light += light(color.red) / float(shownHeight)
  ensure readSurfacePixel(surface, 900, 300, result.box.red, result.box.green, result.box.blue,
                          alpha)
  destroySurface(surface)
  shrinker.close
  destroyTexture(shown)
  destroyTexture(picture)

proc canMixLight(renderer: Renderer): bool =
  var shrinker = newShrinker(renderer)
  defer: shrinker.close
  shrinker.mixesLight

suite "a picture that is shown smaller":
  ensure init(INIT_VIDEO)
  let renderer = createGPURenderer(nil, nil)
  let isPossible = renderer != nil and renderer.canMixLight
  let painted = light(letters.red) / 4

  test "keeps the light of thin lines":
    if not isPossible: skip()
    else: check abs(renderer.shrink(strength = 1).light - painted) < 0.002
  test "loses some if colors are mixed by their numbers":
    if not isPossible: skip()
    else:
      let none = renderer.shrink(strength = 0).light
      let half = renderer.shrink(strength = 0.5).light
      check none < half
      check half < painted * 0.95
  test "keeps its colors":
    if not isPossible: skip()
    else:
      for strength in [0.0, 0.5, 1.0]: check renderer.shrink(strength).box == letters

  if renderer != nil: destroyRenderer(renderer)
  sdl.quit() # or the next suite in this program would go on with the real screen

# --- The look of a CRT ---
# The look of a CRT monitor: how large its picture is, and what the graphics card makes of it.

const
  usualWindows = [(1280, 720), (1280, 800), (1366, 768), (1920, 1080), (1920, 1200), (2560, 1440),
                  (2560, 1600), (2560, 1664), (3024, 1890), (3024, 1964), (3456, 2234),
                  (3840, 2160), (4480, 2520), (5120, 2880), (960, 720), (640, 480), (320, 240)]
  gray = 100'u8

suite "the size of the picture on a CRT monitor":
  test "gives every two lines the same height":
    check (1920, 1080).monitorScale == 2.25
    check (1920, 1200).monitorScale == 2.5
    check (2560, 1440).monitorScale == 3
    check (2560, 1600).monitorScale == 3.25
    check (3024, 1964).monitorScale == 4
    check (3840, 2160).monitorScale == 4.5

  test "is as large as fits where lines cannot be even, or are too fine to matter":
    check (1280, 800).areaOnMonitor == (107, 0, 1066, 800)
    check (5120, 2520).areaOnMonitor == (880, 0, 3360, 2520)

  test "is 4:3 in the middle of every window":
    for window in usualWindows:
      let (left, top, width, height) = window.areaOnMonitor
      check abs(width * 3 - height * 4) <= 4
      check left >= 0 and abs(window[0] - width - 2 * left) <= 1
      check top >= 0 and abs(window[1] - height - 2 * top) <= 1

suite "screens on which the picture is soft":
  test "have less than two pixels for each of the picture's":
    for screen in [(1280, 800), (800, 1280), (1280, 720), (1366, 768)]: check screen.isSoft
    for screen in [(640, 480), (1280, 960), (960, 1280), (1920, 1080), (3024, 1964)]:
      check not screen.isSoft

suite "a mouse on a CRT monitor":
  test "points at the pixel that is there":
    for window in usualWindows:
      let area = window.areaOnMonitor
      let (scale, fitting) = (window.monitorScale, window.fittingScale)
      for (x, y) in [(0, 0), (100, 400), (pictureWidth - 1, pictureHeight - 1)]:
        # The middle of that pixel in the window, and there on a picture that is as large as fits:
        let (inWindowX, inWindowY) = (area.left.float + scale * (x.float + 0.5),
                                      area.top.float + scale * (y.float + 0.5))
        let (pointedX, pointedY) = window.placeOnMonitor(
          pictureWidth / 2 + (inWindowX - window[0] / 2) / fitting,
          pictureHeight / 2 + (inWindowY - window[1] / 2) / fitting)
        check abs(pointedX - x.float - 0.5) <= 1 / scale
        check abs(pointedY - y.float - 0.5) <= 1 / scale

proc show(renderer: Renderer; monitor: var Monitor; window: WindowSize; page, box: uint8;
          boxSize = 8; effects = classicEffects; fineness = 1.0): ptr Surface =
  ## A page of one shade of gray on the monitor, with a small box of another in its middle.
  let shown = newTexture(renderer, window.width, window.height, TEXTUREACCESS_TARGET)
  defer: destroyTexture(shown)
  monitor.begin(window)
  ensure setRenderDrawColor(renderer, page, page, page, uint8.high)
  ensure renderClear(renderer)
  ensure setRenderDrawColor(renderer, box, box, box, uint8.high)
  let half = boxSize div 2
  var place = FRect(x: cfloat(pictureWidth div 2 - half), y: cfloat(pictureHeight div 2 - half),
                    w: cfloat(boxSize), h: cfloat(boxSize))
  ensure renderFillRect(renderer, addr place)
  ensure setRenderTarget(renderer, shown)
  ensure setRenderDrawColor(renderer, 0, 0, 0, uint8.high)
  ensure renderClear(renderer)
  monitor.show(window, effects, fineness)
  result = renderReadPixels(renderer, nil)
  ensure result != nil
  monitor.finish

proc greenAt(surface: ptr Surface; x, y: int): uint8 =
  var red, blue, alpha: uint8
  ensure readSurfacePixel(surface, cint(x), cint(y), red, result, blue, alpha)

proc showStripes(renderer: Renderer; monitor: var Monitor; window: WindowSize;
                 effects: CrtEffects): seq[uint8] =
  ## The green of a row of pixels when a page with thin lines is shown, without a monitor if there
  ## are no effects.
  let page = newTexture(renderer, 2 * pictureWidth, 2 * pictureHeight, TEXTUREACCESS_TARGET)
  let shown = newTexture(renderer, window.width, window.height, TEXTUREACCESS_TARGET)
  var shrinker = newShrinker(renderer)
  ensure setRenderTarget(renderer, page)
  ensure setRenderDrawColor(renderer, gray, gray, gray, uint8.high)
  ensure renderClear(renderer)
  ensure setRenderDrawColor(renderer, 200, 200, 200, uint8.high)
  for x in countup(0, 2 * pictureWidth - 1, 14):
    let line = FRect(x: cfloat(x), y: 0, w: 2, h: 2 * pictureHeight)
    ensure renderFillRect(renderer, addr line)
  if effects == noEffects:
    ensure setRenderTarget(renderer, shown)
    ensure setRenderLogicalPresentation(renderer, pictureWidth, pictureHeight,
                                        LOGICAL_PRESENTATION_LETTERBOX)
    shrinker.draw(page)
    ensure setRenderLogicalPresentation(renderer, 0, 0, LOGICAL_PRESENTATION_DISABLED)
  else:
    monitor.begin(window)
    shrinker.draw(page)
    ensure setRenderTarget(renderer, shown)
    monitor.show(window, effects)
  let surface = renderReadPixels(renderer, nil)
  let area = window.areaOnMonitor
  result = toSeq(area.left ..< area.left + area.width).mapIt(surface.greenAt(it, 101))
  destroySurface(surface)
  shrinker.close
  destroyTexture(shown)
  destroyTexture(page)

suite "the picture on a CRT monitor":
  ensure init(INIT_VIDEO)
  let renderer = createGPURenderer(nil, nil)
  var screen = if renderer != nil: newMonitor(renderer) else: Monitor()
  const windows = [(1280, 800), (1920, 1080), (1920, 1200), (2560, 1440), (3840, 2160)]

  proc shareOfLight(window: WindowSize; shade: uint8): float =
    ## How much light there is on a page of one gray, against that without a monitor.
    let surface = renderer.show(screen, window, page = shade, box = shade)
    let area = window.areaOnMonitor
    var sum = 0.0
    const (across, down) = (60, 90) # whole numbers of lines and dots at every size
    for y in 0 ..< down:
      for x in 0 ..< across: sum += light(surface.greenAt(area.left + 200 + x, area.top + 180 + y))
    destroySurface(surface)
    sum / float(across * down) / light(shade)

  test "is scaled as without effects":
    if not screen.works: skip()
    else:
      var weak = noEffects
      weak[scanlines] = lowEffect
      for window in [(1280, 800), (1280, 960)]:
        let (plain, lined) = (renderer.showStripes(screen, window, noEffects),
                              renderer.showStripes(screen, window, weak))
        checkpoint $window & ": " & $plain[0 .. 30] & " and " & $lined[0 .. 30]
        check plain.max > 190 # The lines are there.
        check zip(plain, lined).allIt(abs(it[0].int - it[1].int) <= 5)

  test "is about as bright as before, by as much in every window":
    if not screen.works: skip()
    else:
      let shares = windows.mapIt(it.shareOfLight(gray))
      checkpoint $shares
      check shares.min > 0.9 and shares.max < 1.25 # The glow gives more than the colors lose.
      check shares.max - shares.min < 0.03

  test "leaves enough light in the dark parts of photos":
    const darkGray = 30'u8
    if not screen.works: skip()
    else:
      let shares = windows.mapIt(it.shareOfLight(darkGray))
      checkpoint $shares
      check shares.min > 0.6 # without the lift it is less than 0.57

  test "makes the dark parts of photos no more grainy than they are":
    const (grass, grain, dot) = (64'u8, 76'u8, 2)
    const window = (width: 3840, height: 2160)
    proc shareOfGrain(page, box: uint8): float =
      ## How much brighter the dot in the middle is than the page, against that without a monitor.
      var lights: array[2, float]
      for i, color in [page, box]:
        let surface = renderer.show(screen, window, page = page, box = color, boxSize = dot)
        for y in -2 .. 1:
          for x in -3 .. 2:
            lights[i] += light(surface.greenAt(window.width div 2 + x, window.height div 2 + y))
        destroySurface(surface)
      (lights[1] / lights[0] - 1) / (light(box) / light(page) - 1)
    if not screen.works: skip()
    else:
      checkpoint $shareOfGrain(grass, grain)
      check shareOfGrain(grass, grain) < 1.0

  test "has weaker lines on dark pages":
    if not screen.works: skip()
    else:
      proc unevenness(shade: uint8): float =
        ## How far the lines are apart in light, against the darkest of them.
        const window = (width: 2560, height: 1440)
        let surface = renderer.show(screen, window, page = shade, box = shade)
        var lights: seq[float]
        for y in 0 ..< 6:
          var row = 0.0
          for x in 0 ..< 6: row += light(surface.greenAt(window.width div 2 + x, 600 + y))
          lights.add row
        destroySurface(surface)
        lights.max / lights.min - 1
      checkpoint $unevenness(60) & " and " & $unevenness(gray)
      check unevenness(60) < 0.6 * unevenness(gray)

  test "leaves white letters on a dark page as bright as they are":
    if not screen.works: skip()
    else:
      for window in windows:
        let surface = renderer.show(screen, window, page = 0, box = uint8.high)
        for y in -4 .. 4: check surface.greenAt(window[0] div 2, window[1] div 2 + y) >= 254
        destroySurface(surface)

  test "darkens light gray strokes on a dark page, but not those on a gray button":
    const (letters, button, stroke) = (202'u8, 101'u8, 2)
    if not screen.works: skip()
    else:
      for window in windows:
        func middle(surface: ptr Surface): float =
          result = 0.0
          for y in -1 .. 0:
            for x in -1 .. 0:
              result += light(surface.greenAt(window[0] div 2 + x, window[1] div 2 + y)) / 4
        let name = renderer.show(screen, window, page = 0, box = letters, boxSize = stroke)
        let label = renderer.show(screen, window, page = button, box = letters, boxSize = stroke)
        checkpoint $window & ": " & $name.middle & " and " & $label.middle
        # Two pixels in black always have less light in them than two in gray, 0.86 times as much.
        check name.middle / label.middle in 0.76 .. 0.83
        var effects = classicEffects
        effects[highlights] = noEffect
        let plain = renderer.show(screen, window, page = button, box = letters, boxSize = stroke,
                                  effects = effects)
        check label.middle > 0.99 * plain.middle
        for surface in [name, label, plain]: destroySurface(surface)

  test "is as without a monitor if there is no effect":
    if not screen.works: skip()
    else:
      for shade in [0'u8, 30, gray, 202, 255]:
        let surface = renderer.show(screen, (1920, 1080), page = shade, box = 255 - shade,
                                    effects = noEffects)
        check abs(int(surface.greenAt(300, 200)) - int(shade)) <= 1
        check abs(int(surface.greenAt(960, 540)) - int(255 - shade)) <= 1
        destroySurface(surface)

  test "changes more with each level of an effect, also on small screens":
    proc read(window: WindowSize; effect: CrtEffect; level: EffectLevel): seq[uint8] =
      ## What is around the edge of a light box that has the size of a letter's stroke.
      result = @[]
      var effects = noEffects
      effects[effect] = level
      let surface = renderer.show(screen, window, page = 40, box = 202, boxSize = 4,
                                  effects = effects)
      for y in -12 ..< 12:
        for x in -12 ..< 12: result.add surface.greenAt(window.width div 2 + x,
                                                        window.height div 2 + y)
      destroySurface(surface)
    if not screen.works: skip()
    else:
      for window in [(1280, 800), (1280, 960), (1920, 1440)]:
        for effect in CrtEffect:
          let plain = window.read(effect, noEffect)
          var last = 0
          for level in lowEffect .. highEffect:
            var change = 0
            for (now, before) in zip(window.read(effect, level), plain):
              change += abs(int(now) - int(before))
            checkpoint $window & " " & $effect & " " & $level & ": " & $change
            check change > last
            last = change

  test "has dots that can be seen, also on a finer screen":
    proc unevenness(level: EffectLevel; fineness: float): float =
      ## How far places are apart in light if the eye mixes what is less than a point wide.
      var effects = noEffects
      effects[phosphorDots] = level
      let eye = int(fineness) + 1
      let surface = renderer.show(screen, (1920, 1440), page = gray, box = gray,
                                  effects = effects, fineness = fineness)
      var lights: seq[float]
      for y in 0 ..< 12:
        for x in 0 ..< 12:
          var sum = 0.0
          for i in 0 ..< eye * eye:
            sum += light(surface.greenAt(400 + x + i mod eye, 400 + y + i div eye))
          lights.add sum
      destroySurface(surface)
      lights.max / lights.min - 1
    if not screen.works: skip()
    else:
      for fineness in [1.0, 2.0]:
        let shares = [lowEffect, mediumEffect, highEffect].mapIt(it.unevenness(fineness))
        checkpoint $fineness & ": " & $shares
        check shares[0] > 0.05 and shares[1] > 1.5 * shares[0] and shares[2] > 1.5 * shares[1]

  test "has lines, and nothing around it":
    if not screen.works: skip()
    else:
      for window in windows:
        let surface = renderer.show(screen, window, page = gray, box = gray)
        let area = window.areaOnMonitor
        var greens: set[uint8]
        for y in 0 ..< 18: greens.incl surface.greenAt(window[0] div 2, area.top + 180 + y)
        check greens.len > 1
        check surface.greenAt(area.left - 1, window[1] div 2) == 0
        destroySurface(surface)

  if renderer != nil:
    screen.close
    destroyRenderer(renderer)
  sdl.quit() # or the next suite in this program would go on with the real screen
