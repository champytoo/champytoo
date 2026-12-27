## Championship Manager 97/98: the window, and the original running beside it.
##
##     championship_manager [--verbose]

import std/[options, os, times]
import app/[folders, session, window]
import host/[computer, disk, graphics_card]

const
  title = "Championship Manager 97/98"
  busyAfter = initDuration(milliseconds = 250) ## without a request, the pointer says "busy"

proc act(window: var GameWindow; session: Session; action: PlayerAction): bool =
  ## Do what the player asks; false to leave.
  case action.kind
  of mouseAction: session.sendMouse(action.mouse)
  of keyAction: session.sendKey(action.code)
  of fullscreenAction: window.toggleFullscreen
  of savePictureAction:
    window.savePicture(saveFolder() / now().format("'picture-'yyyyMMdd-HHmmss'.png'"))
  of leaveAction: return false
  true

proc play(window: var GameWindow; session: Session; verbose: bool): Option[Ending] =
  ## Go on until the player leaves, or until the original ends: then return why.
  let picture = new Picture
  var palette: Palette
  while true:
    for action in window.nextActions:
      if not window.act(session, action): return none(Ending)
    while (let event = session.nextEvent; event.isSome):
      if verbose: stderr.writeLine(event.get)
    if session.ending.isSome: return session.ending
    window.showBusy(session.silence > busyAfter)
    session.look(picture[], palette)
    window.show(picture[], palette)

proc main() =
  let game = findGame()
  if game.isNone:
    showProblem(title, "The game's files were not found.\n\n" &
        "Put your copy of Championship Manager 97/98, with the official patch (v2.93), in\n" &
        saveFolder() / "cm9798-official")
    quit(QuitFailure)
  let window = new GameWindow
  window[].open(title)
  let session = startSession(newDisk(game.get, writtenFolder()))
  let ending = window[].play(session, verbose = "--verbose" in commandLineParams())
  window[].close
  if ending.isSome and ending.get.reason == failed:
    stderr.writeLine(ending.get.message)
    quit(QuitFailure)
  quit(QuitSuccess) # at once: the original may be in the middle of a long computation

when isMainModule: main()
