## A game of the port's own beside the window, but without one: what goes from one thread to the
## other.
##
## Needs nothing of the original.

import std/[monotimes, options, os, sequtils, times]
import app/[controller, game_session, player_event, window_display]
import io/game_files
import play/typing as text_typing
import sim/random
import ui/[areas, bars, controls, display, draw_commands, folder_answer, mouse, page, typing]
import invented_files, suites

const
  timeLimit = initDuration(seconds = 20)
  longWork = 300 ## milliseconds
  (askButton, workButton, folderButton, failButton) = (1, 2, 3, 4)

var chosenLast: Channel[string] ## what the game was told
chosenLast.open

proc playMenu(display: WindowDisplay) {.gcsafe.} =
  ## A game with one page, on which one can type, let it compute and let it fail.
  while true:
    var page = newPage(display.lettering, Photo(file: "gen_3.pcx"))
    for number in askButton .. failButton:
      page.addBox(area(100, 60 * number, 200, 40), box(green))
      page.targets.add Target(number: number, area: area(100, 60 * number, 200, 40),
                              box: some(box(green)))
    page.targets.add Target(number: doneTarget, area: bottomBar)
    display.show(page)
    case display.ask
    of askButton: discard display.letType(TextRequest(title: "Title", mostLetters: 9))
    of workButton: sleep(longWork)
    of folderButton: chosenLast.send(display.askForFolder("/games").folder)
    of failButton: raise newException(ValueError, "it is broken")
    else: return

proc start(): GameSession =
  startSession(openGameFiles(inventedFolder), Random(state: 1997), playMenu)

proc becomes(session: GameSession; isSo: proc (): bool): bool =
  ## Is it so before long?
  let began = getMonoTime()
  while getMonoTime() - began < timeLimit:
    if isSo(): return true
    sleep(1)
  false

proc waitForMenu(session: GameSession) =
  require session.becomes(proc (): bool = session.page.controls.len == failButton + 1)

proc press(session: GameSession; number: int) =
  session.waitForMenu
  let (x, y) = session.page.controls.filterIt(it.number == number)[0].middle
  for buttons in [{}, {leftButton}, {}]:
    session.sendMouse(MouseState(x: x, y: y, buttons: buttons))

proc endsAs(session: GameSession; reason: EndReason): bool =
  session.becomes(proc (): bool = session.ending.isSome) and session.ending.get.reason == reason

proc act(session: GameSession; mouse: var MouseState; events: seq[PlayerEvent]) =
  for event in events:
    if event.kind == mouseEvent:
      mouse = event.mouse
      session.sendMouse(mouse)
    elif event.kind == keyEvent: session.sendKey(event.code)

func isOn(mouse: MouseState; control: Control): bool =
  mouse.x in control.x ..< control.x + control.width and
    mouse.y in control.y ..< control.y + control.height

proc typeByController(session: GameSession): Option[char] =
  ## Go to the button for a text with a controller, press it, and return the letter that is chosen.
  var controller: Controller
  var mouse = restingMouse()
  proc screen(): Screen =
    Screen(page: session.page, mouse: mouse, typing: session.typing)
  let ask = session.page.controls.filterIt(it.number == askButton)[0]
  for _ in 1 .. failButton + 1:
    if mouse.isOn(ask): break
    session.act(mouse, controller.press(screen(), upCommand))
    session.act(mouse, controller.release(screen(), upCommand))
  session.act(mouse, controller.press(screen(), actionCommand))
  session.act(mouse, controller.release(screen(), actionCommand))
  if session.becomes(proc (): bool = session.typing.isTyping):
    session.act(mouse, controller.press(screen(), upCommand))
    discard session.becomes(proc (): bool = session.typing.lastLetter.isSome)
    session.typing.lastLetter
  else: none(char)

suite "a game of the port's own":
  test "takes clicks and ends when the player quits":
    let session = start()
    session.press(doneTarget)
    check session.endsAs(exited)

  test "hands over whole pictures":
    let session = start()
    session.waitForMenu
    check session.takeNews.drawings.countIt(it.kind == showCommand) == 1
    check session.takeNews.drawings.len == 0
    session.leave
    check session.endsAs(left)

  test "hands over a picture together with what can be clicked on it":
    let session = start()
    var news = session.takeNews
    check session.becomes(proc (): bool =
      if news.drawings.len == 0: news = session.takeNews
      news.drawings.len > 0)
    check news.page.controls.len == failButton + 1
    session.leave
    check session.endsAs(left)

  test "ends when the window is closed, whatever it waits for":
    for number in [askButton, workButton]:
      let session = start()
      session.press(number)
      session.leave
      check session.endsAs(left)

  test "says why it failed":
    let session = start()
    session.press(failButton)
    check session.endsAs(failed)
    check session.ending.get.message == "it is broken"

  test "says when it computes and when it waits":
    let session = start()
    session.waitForMenu
    sleep(longWork)
    check session.silence == DurationZero
    session.press(workButton)
    check session.becomes(proc (): bool = session.silence.inMilliseconds > longWork div 2)
    check session.becomes(proc (): bool = session.silence == DurationZero)
    session.leave
    check session.endsAs(left)

  test "has the player choose a folder in a dialog of the window":
    let session = start()
    session.press(folderButton)
    var question = none(string)
    check session.becomes(proc (): bool =
      question = session.takeFolderQuestion
      question.isSome)
    check question == some("/games")
    session.sendKey(uint16('a')) # which is not meant for the game
    session.sendFolder(chosen("/games/mine"))
    check chosenLast.recv == "/games/mine"
    check session.takeFolderQuestion.isNone
    session.leave
    check session.endsAs(left)

  test "can be played with a controller":
    let session = start()
    session.waitForMenu
    check session.typeByController.isSome
    session.leave
    check session.endsAs(left)
