## The look of a CRT monitor: how large its picture is, and what the graphics card makes of it.
##
## Needs nothing of the original.

import std/math
import app/[monitor, sdl, textures]
import ui/pictures
import suites

const
  usualWindows = [(1280, 720), (1280, 800), (1366, 768), (1920, 1080), (1920, 1200), (2560, 1440),
                  (2560, 1600), (2560, 1664), (3024, 1890), (3024, 1964), (3456, 2234),
                  (3840, 2160), (4480, 2520), (5120, 2880), (960, 720), (640, 480), (320, 240)]
  gray = 100'u8

func light(value: uint8): float =
  ## How much light a stored number stands for.
  let share = float(value) / 255
  if share <= 0.04045: share / 12.92 else: pow((share + 0.055) / 1.055, 2.4)

suite "the size of the picture on a CRT monitor":
  test "gives all lines the same height, or two as much as the next two":
    check (1920, 1080).monitorScale == 2
    check (1920, 1200).monitorScale == 2.5
    check (2560, 1440).monitorScale == 3
    check (2560, 1600).monitorScale == 3
    check (3024, 1964).monitorScale == 4
    check (3840, 2160).monitorScale == 4.5

  test "is as large as fits where lines cannot be even, or are too fine to matter":
    check (1280, 800).areaOnMonitor == (106, 0, 1067, 800)
    check (5120, 2520).areaOnMonitor == (880, 0, 3360, 2520)

  test "is 4:3 in the middle of every window":
    for window in usualWindows:
      let (left, top, width, height) = window.areaOnMonitor
      check abs(width * 3 - height * 4) <= 4
      check left >= 0 and abs(window[0] - width - 2 * left) <= 1
      check top >= 0 and abs(window[1] - height - 2 * top) <= 1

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

proc showGray(renderer: Renderer; monitor: Monitor; window: WindowSize): ptr Surface =
  ## A gray picture on the monitor.
  let shown = newTexture(renderer, window.width, window.height, TEXTUREACCESS_TARGET)
  defer: destroyTexture(shown)
  monitor.begin
  ensure setRenderDrawColor(renderer, gray, gray, gray, uint8.high)
  ensure renderClear(renderer)
  ensure setRenderTarget(renderer, shown)
  ensure setRenderDrawColor(renderer, 0, 0, 0, uint8.high)
  ensure renderClear(renderer)
  monitor.show(window)
  result = renderReadPixels(renderer, nil)
  ensure result != nil
  monitor.finish

proc greenAt(surface: ptr Surface; x, y: int): uint8 =
  var red, blue, alpha: uint8
  ensure readSurfacePixel(surface, cint(x), cint(y), red, result, blue, alpha)

suite "the picture on a CRT monitor":
  ensure init(INIT_VIDEO)
  let renderer = createGPURenderer(nil, nil)
  let screen = if renderer != nil: newMonitor(renderer) else: Monitor()
  const windows = [(1280, 800), (1920, 1080), (1920, 1200), (2560, 1440), (3840, 2160)]

  test "has as much light as before":
    if not screen.works: skip()
    else:
      for window in windows:
        let surface = renderer.showGray(screen, window)
        let area = window.areaOnMonitor
        var sum = 0.0
        const (across, down) = (60, 90) # whole numbers of lines and dots at every size
        for y in 0 ..< down:
          for x in 0 ..< across: sum += light(surface.greenAt(area.left + 200 + x,
                                                              area.top + 180 + y))
        destroySurface(surface)
        check abs(sum / float(across * down) / light(gray) - 1) < 0.02

  test "has lines, and nothing around it":
    if not screen.works: skip()
    else:
      for window in windows:
        let surface = renderer.showGray(screen, window)
        let area = window.areaOnMonitor
        var greens: set[uint8]
        for y in 0 ..< 18: greens.incl surface.greenAt(window[0] div 2, area.top + 180 + y)
        check greens.len > 1
        check surface.greenAt(area.left - 1, window[1] div 2) == 0
        destroySurface(surface)

  if renderer != nil:
    var screen = screen
    screen.close
    destroyRenderer(renderer)
  sdl.quit() # or the next suite in this program would go on with the real screen
