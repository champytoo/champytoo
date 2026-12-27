## The original running beside the window, but without one: it has to reach New Game and come back.

import std/[monotimes, options, os, sequtils, times, unittest]
import app/session
import host/[computer, controls, disk, graphics_card, input]
import player

const timeLimit = initDuration(seconds = 20)

proc waitForControls(session: Session; expected: seq[int]): seq[Control] =
  ## The controls of the next page, once they are the expected ones.
  let began = getMonoTime()
  while getMonoTime() - began < timeLimit and session.ending.isNone:
    result = session.controls
    if result.mapIt(it.number) == expected: return
    sleep(5)
  checkpoint("the controls are " & $result.mapIt(it.number))
  fail()

proc click(session: Session; x, y: int) =
  for buttons in [{}, {leftButton}, {}]:
    session.sendMouse(MouseState(x: x, y: y, buttons: buttons))

proc press(session: Session; controls: seq[Control]; number: int) =
  let (x, y) = controls.filterIt(it.number == number)[0].middle
  session.click(x, y)

suite "a session":
  test "shows pictures and takes clicks while the window goes on":
    let session = startSession(newDisk(gameFolder, newFolder()))
    sleep(300) # the logos wait for a click
    session.click(320, 240)
    session.press(session.waitForControls(@[0, 4, 5, 6, 7, 99]), 0)
    session.press(session.waitForControls(@[0, 1, 2, 3, 4, 5, 6, 7, 8, 99]), 0)
    session.press(session.controls, 99)
    discard session.waitForControls(@[1, 2, 3, 4, 5, 6, 7, 99])
    let picture = new Picture
    var palette: Palette
    session.look(picture[], palette)
    check picture[].deduplicate.len > 20
    check palette[picture[0]] != Color()

  test "ends when the window is closed":
    let session = startSession(newDisk(gameFolder, newFolder()),
                               SessionOptions(autosavePath: newFolder() / "autosave"))
    session.leave
    let began = getMonoTime()
    while session.ending.isNone and getMonoTime() - began < timeLimit: sleep(5)
    check session.ending.get.reason == left
