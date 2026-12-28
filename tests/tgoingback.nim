## Where the Escape key leads, and B on a controller.
##
## Needs nothing of the original.

import std/[options, os, sequtils]
import app/[exchange, keyboard, photos, window_display]
import io/game_files
import play/menus/new_game
import sim/random
import ui/[bars, display, game_fonts, letters, main_menu, page, start_menu]
import invented_files, own_games, scripts, suites
from folders import newFolder

const
  (englishLeague, slot, someClub) = (0, 1, 1)
  creation = [startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yesTarget,
              doneTarget]
  backKeys = [escapeKey, backKey]
  menuWords = ["Competition", "Squad", "Manager"] ## Only the main menu has them all.
  paths = [@[ord(competitionsItem)], @[ord(competitionsItem), 0], @[ord(squadsItem)],
           @[ord(squadsItem), 0], @[ord(managersItem)], @[ord(transfersItem)],
           @[ord(optionsItem)], @[ord(optionsItem), ord(OptionsItem.choicesItem)],
           @[ord(optionsItem), ord(creditsItem)]]

proc newStudio(): tuple[script: Script, display: WindowDisplay] =
  let script = newScript()
  (script, newWindowDisplay(newExchange(), script,
                            newPhotos(openGameFiles(inventedFolder), Random(state: 1)),
                            readGameFonts().measure))

func isMenu(texts: seq[string]): bool = menuWords.allIt(it in texts)

proc showDone(display: Display) =
  var page = newPage(display.lettering)
  page.addDone
  display.show(page)

proc walk(back: int; steps: proc (path: seq[int]): int) =
  ## Go to each page from the main menu, and back with so many presses of a key. One more does
  ## nothing.
  var clicks = @creation
  for path in paths: clicks.add path & repeat(back, path.steps + 1)
  let folder = newFolder()
  let played = folder.playUntilClosed(newAutosave(folder / "autosave"), ["", "Ada", "Lovelace"],
                                      clicks & @[ord(optionsItem), ord(saveItem), yesTarget],
                                      leaves = false, skipsNews = true,
                                      gameFolder = inventedFolder)
  let texts = played.clicker.texts
  var first = texts.len - 3 # the clicks that end the game
  for i in countdown(paths.high, 0):
    let way = paths[i].len + paths[i].steps
    first -= way + 1
    for step in 1 ..< way: check texts[first + step].len > 0 and not texts[first + step].isMenu
    check texts[first + way].isMenu
    if back == stepBack: check texts[first + way + 1].len == 0

proc givesUpAlone(key: SpecialKey): bool =
  ## Does a key only end a text that is typed above the main menu, and not leave the page too?
  let (script, display) = newStudio()
  var isGivenUp = false
  script.press(uint16(key))
  display.untilBack(proc () = isGivenUp = display.askForKey("abc").kind == givesUp)
  isGivenUp

suite "going back":
  test "by one step leads from all that is opened from the main menu, but not from that":
    walk(stepBack, proc (path: seq[int]): int = path.len)

  test "with the Escape key leads to the main menu at once":
    walk(escape, proc (path: seq[int]): int = 1)

  test "does nothing where Done leads on":
    for key in backKeys:
      let (script, display) = newStudio()
      display.showDone
      script.press(uint16(key))
      expect ScriptOver: discard display.ask

  test "is the same as Done on a page that the player has opened":
    for key in backKeys:
      let (script, display) = newStudio()
      display.visit:
        display.showDone
        script.press(uint16(key))
        check display.ask == doneTarget
      display.showDone
      script.press(uint16(key))
      expect ScriptOver: discard display.ask

  test "is the answer that changes nothing":
    for key in backKeys:
      let (script, display) = newStudio()
      script.press(uint16(key))
      check not display.confirm(Message(title: "Title", text: "Really?"))

  test "leads from the choice of leagues, whose Done leads on":
    for key in backKeys:
      let (script, display) = newStudio()
      script.press(uint16(key))
      check display.chooseLeagues("folder").isNone

  test "gives up a text, and with the Escape key also what is above the main menu":
    check backKey.givesUpAlone
    check not escapeKey.givesUpAlone
