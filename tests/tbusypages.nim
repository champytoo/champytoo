## Pages about something that is being done, and how long they can be seen.
##
## Needs nothing of the original.

import std/[os, times]
import app/[exchange, photos, window_display]
import io/game_files
import mode/game_shelf
import sim/random
import ui/[bars, display, game_fonts, letters, main_menu, page, start_menu]
import invented_files, own_games, scripts, suites
from folders import newFolder

const
  work = initDuration(milliseconds = 200)
  longWork = initDuration(seconds = 2)
  (englishLeague, slot, someClub) = (0, 1, 1)
  creation = [startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yesTarget,
              doneTarget, ord(optionsItem), ord(saveItem), yesTarget]

proc newBusyDisplay(exchange: exchange.Exchange; script: Script): WindowDisplay =
  newWindowDisplay(exchange, script, newPhotos(openGameFiles(inventedFolder), Random(state: 1)),
                   readGameFonts().measure)

proc measure(work, leastTime: Duration): Duration =
  ## How long a page about some work is seen before the next one comes.
  let script = newScript()
  let display = newBusyDisplay(newExchange(), script)
  display.showBusy(Message(text: "Saving", isLine: true), leastTime)
  let began = script.time
  script.letPass(work)
  display.show(newPage(display.lettering))
  script.time - began

suite "a page about something that is being done":
  test "stays for its least time, of which the work is a part":
    check measure(work, noticeableTime) == noticeableTime
    check measure(DurationZero, noticeableTime) == noticeableTime

  test "goes at once when the work has taken longer, or when it has no least time":
    check measure(longWork, noticeableTime) == longWork
    check measure(work, DurationZero) == work

  test "does not make the page after the next one wait":
    let script = newScript()
    let display = newBusyDisplay(newExchange(), script)
    display.showBusy(Message(text: "Saving", isLine: true), noticeableTime)
    for page in 1 .. 3:
      display.show(newPage(display.lettering))
      display.finish
    check script.time == noticeableTime

  test "comes for all that is done for a new game, but not where nothing has to be done":
    let folder = newFolder()
    let played = folder.playUntilClosed(newAutosave(folder / "autosave"), ["", "Ada", "Lovelace"],
                                        creation, leaves = false, skipsNews = true,
                                        gameFolder = inventedFolder)
    for step in LoadingStep:
      check (played.clicker.findPages($step).len > 0) == (step notin emptySteps)
