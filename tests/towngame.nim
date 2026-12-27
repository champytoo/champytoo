## A whole game of the port alone, with no original behind it, as far as there is one.

import std/[deques, options, sequtils, strutils]
import app/[exchange, photos, window_display]
import host/hosted_world
import io/[game_files, official_files]
import offices/own_game
import sim/random
import ui/[bars, competition_menus, game_fonts, letters, main_menu as front_menu, squad, start_menu]
import world/game_store
import clickers, states, suites
from ui/player import PlayerAction
from player import Player, close, computer, gameFolder, newFolder

const
  (englishLeague, slot, astonVilla, first) = (0, 1, 1, 0) ## places in lists
  usualName = "" ## the one that is there already
  creation = [startTargets[newGameItem], englishLeague, doneTarget, slot, astonVilla, yesTarget,
              doneTarget, doneTarget]
  names = [usualName, "Ada", "Lovelace"]
  firstNews = 8 ## more pages about what the competitions have planned
  dayNews = 4 ## pages until the menu opens again

proc play(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  ## Type and click all this from the first menu on, until the program ends. Returns what was seen.
  let (files, exchange, luck) = (openGameFiles(gameFolder), newExchange(), Random(state: 1997))
  result = newClicker(exchange)
  result.numbers = clicks.toDeque
  result.words = words.toDeque
  let display = newWindowDisplay(exchange, result, newPhotos(files, luck),
                                 files.readGameFonts.measure)
  display.playOwnGame(gameFolder, folder, luck)
  doAssert result.numbers.len == 0, "the program ended too soon"

proc putGame(folder: string; player: Player) =
  ## Let a game that was begun with the original be the only saved one.
  let store = newGameStore(folder)
  store.open(openOfficial(gameFolder))
  store.slot = some(SlotNumber(slot))
  store.name(slot, "From the original")
  store.save(player.computer.readWorld)
  player.close

func findPages(clicker: Clicker; text: string): seq[int] =
  ## Which pages said this. The words of a letter are drawn one by one.
  for number, texts in clicker.texts:
    if text in texts.deduplicate(isSorted = true).join(" "): result.add number

suite "a game of the port alone":
  test "is created, looked at, saved and restored":
    let folder = newFolder()
    let game = folder.play(names, creation.toSeq & doneTarget.repeat(firstNews) & @[
      ord(squadsItem), first, nameTarget, ord(manage), doneTarget, doneTarget,
      ord(generalButton), doneTarget, ord(fixturesButton), doneTarget, doneTarget, doneTarget,
      ord(goOnItem), doneTarget, ord(optionsItem), ord(saveItem), yesTarget])
    check game.findPages("Player #1 to manage Aston Villa ?").len == 1
    check game.findPages("Aston Villa Squad").len == 4
    check game.findPages("Asking Price").len == 1 # among what can be done about the player
    check game.findPages("Aston Villa Info").len == 1
    check game.findPages("Aston Villa Fixtures").len == 1
    check game.findPages("Season 1997/8").len == 1
    check game.findPages("Charity Shield").len == 1
    check game.findPages("Leicester").len > 0 # the first of the season's matches
    check game.findPages("Wednesday 23rd July 1997").len == 1
    let restored = folder.play([], startTargets[restoreItem], ord(squadsItem), first,
                               doneTarget, doneTarget, ord(goOnItem), doneTarget,
                               ord(optionsItem), ord(saveItem), yesTarget)
    check restored.findPages("matches are played").len == 1
    check restored.findPages("Aston Villa Squad").len == 1

  test "goes on from day to day after one that was begun with the original":
    let folder = newFolder()
    folder.putGame(restore(mainMenu))
    let game = folder.play([], @[startTargets[restoreItem], ord(competitionsItem),
                           ord(internationalTopic), first, doneTarget, doneTarget, doneTarget,
                           ord(goOnItem)] & doneTarget.repeat(dayNews) &
                           @[ord(optionsItem), ord(saveItem), yesTarget])
    check game.findPages("Competition Info").len > 0
    check game.findPages("Wednesday 16th July 1997").len > 0
    check game.findPages("Sunday 20th July 1997").len == 1

  test "ends at the first menu":
    let start = newFolder().play([], startTargets[restoreItem], doneTarget, doneTarget)
    check start.findPages("No saved games exist").len == 1
