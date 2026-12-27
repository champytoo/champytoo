## The original running beside the window, but without one: it has to reach New Game and come back.

import std/[importutils, monotimes, options, os, sequtils, times]
import app/[autosave, session]
import host/[computer, controls, disk, drawing, graphics_card, input]
import ui/game_fonts
import canvas, player, states, suites

privateAccess(Session) # for the original in it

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

proc pixels(session: Session): ref Picture =
  ## What is on the original's screen now, perhaps half drawn.
  result = new Picture
  let computer = session.original.computer
  computer.card.copyPicture(computer.memory, result[])

proc showsColors(session: Session): bool =
  ## Does the picture have many colors, once the original has faded it in?
  let began = getMonoTime()
  while getMonoTime() - began < timeLimit:
    let picture = session.pixels
    let palette = session.original.computer.card.readPalette
    if picture[].deduplicate.len > 20 and palette[picture[0]] != Color(): return true
    sleep(5)

proc follows(canvas: PlainCanvas; session: Session): bool =
  ## Is the same picture on the screen, once all that was drawn is carried out?
  let began = getMonoTime()
  while getMonoTime() - began < timeLimit:
    for command in session.takeDrawings: canvas.carryOut(command)
    if canvas.pictures[shownScreen][] == session.pixels[]: return true
    sleep(5)

suite "a session":
  test "shows pictures and takes clicks while the window goes on":
    let session = startSession(newDisk(gameFolder, newFolder()))
    sleep(300) # the logos wait for a click
    session.click(320, 240)
    session.press(session.waitForControls(@[0, 4, 5, 6, 7, 99]), 0)
    session.press(session.waitForControls(@[0, 1, 2, 3, 4, 5, 6, 7, 8, 99]), 0)
    session.press(session.controls, 99)
    discard session.waitForControls(@[1, 2, 3, 4, 5, 6, 7, 99])
    check session.showsColors

  test "tells all that the original draws":
    let disk = newDisk(gameFolder, newFolder())
    let session = startSession(disk)
    let canvas = newPlainCanvas(disk.game.readGameFonts)
    sleep(300)
    session.click(320, 240)
    let controls = session.waitForControls(@[0, 4, 5, 6, 7, 99])
    check canvas.follows(session)
    session.press(controls, 0)
    discard session.waitForControls(@[0, 1, 2, 3, 4, 5, 6, 7, 8, 99])
    check canvas.follows(session)

  test "tells what is on the screen after going on from an autosave":
    let path = newFolder() / "autosave"
    let player = restore(mainMenu)
    var kept = newAutosave(path, getMonoTime())
    kept.save(player.original, getMonoTime())
    let disk = player.computer.disk
    let session = startSession(disk, SessionOptions(autosavePath: path))
    let canvas = newPlainCanvas(disk.game.readGameFonts)
    let shown = session.takeDrawings
    check shown.anyIt(it.kind == pointerShapeCommand)
    for command in shown: canvas.carryOut(command)
    let isAsOnPage = canvas.pictures[shownScreen][] == canvas.pictures[hiddenPage][]
    check isAsOnPage # so the original's pointer is not there
    session.sendMouse(MouseState(x: 5, y: 5)) # the original draws it again where it is then
    check canvas.follows(session)
    session.press(session.waitForControls(mainMenuControls.toSeq), 2)
    check canvas.follows(session)

  test "ends when the window is closed":
    let session = startSession(newDisk(gameFolder, newFolder()),
                               SessionOptions(autosavePath: newFolder() / "autosave"))
    session.leave
    let began = getMonoTime()
    while session.ending.isNone and getMonoTime() - began < timeLimit: sleep(5)
    check session.ending.get.reason == left
