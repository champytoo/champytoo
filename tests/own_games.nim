## Playing a whole game of the port alone, by a list of clicks.

import std/[deques, os, sequtils, strutils]
import app/[exchange, photos, window_display]
import io/[game_files, official_files]
from play/menus/game_shelf import Place
import play/whole_game
import sim/[bugs, random]
import ui/[game_fonts, start_menu]
import world/[game_store, worlds]
import clickers
from folders import gameFolder
export bugs, clickers, game_store, newAutosave, worlds

type Played* = object
  ## What was seen of a game, and what became of it.
  clicker*: Clicker
  world*: World
  display*: WindowDisplay
  wasClosed*: bool ## The program did not end by itself.

proc newWindow(exchange: exchange.Exchange; clicker: Clicker; luck: Random;
               files: GameFiles): WindowDisplay =
  ## A window for somebody who clicks, which nobody can see.
  newWindowDisplay(exchange, clicker, newPhotos(files, luck), readGameFonts().measure)

proc playWith*(folder: string; autosave: Autosave; luck: Random;
               prepare: proc (clicker: Clicker; world: World); places: seq[Place] = @[];
               kept: set[Bug] = {}; gameFolder = gameFolder;
               remember: proc (folder: string) {.gcsafe.} = nil): Played =
  ## Let somebody play who was prepared for it, until they close the window or the program ends.
  ## Games of the original are in the `places`, and the files of the game in the `gameFolder`.
  let exchange = newExchange()
  let clicker = newClicker(exchange)
  let display = newWindow(exchange, clicker, luck, openGameFiles(gameFolder))
  let game = display.newWholeGame(gameFolder, folder, luck, autosave, places, kept, remember)
  result = Played(clicker: clicker, world: game.world, display: display)
  prepare(clicker, game.world)
  try: game.play
  except PlayerLeft: result.wasClosed = true

proc playUntilClosed*(folder: string; autosave: Autosave; words: openArray[string];
                      clicks: openArray[int]; wanders = 0; leaves = true; skipsNews = false;
                      places: seq[Place] = @[]; gameFolder = gameFolder): Played =
  ## Type and click all this, and so many things at random, and then close the window.
  let (words, clicks) = (words.toDeque, clicks.toDeque)
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (clicks, words)
    (clicker.wanders, clicker.leaves, clicker.skipsNews) = (wanders, leaves, skipsNews)
  result = folder.playWith(autosave, Random(state: 1997), prepare, places,
                           gameFolder = gameFolder)
  doAssert result.clicker.numbers.len == 0, "the program ended too soon"

proc play*(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  ## Type and click all this from the first menu on, until the program ends. Returns what was seen.
  ## News that comes before the next thing to click is only read.
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks,
                         leaves = false, skipsNews = true).clicker

proc putGame*(folder: string; world: World; slot: SlotNumber; gameFolder = gameFolder) =
  ## Let a game be the only saved one. It was saved last when it says so itself.
  let store = newGameStore(folder)
  store.open(openOfficial(gameFolder))
  store.put(slot, "From the original", world)

func findPages*(clicker: Clicker; text: string): seq[int] =
  ## Which pages said this. The words of a letter are drawn one by one.
  result = @[]
  for number, texts in clicker.texts:
    if text in texts.deduplicate(isSorted = true).join(" "): result.add number

func saveOf*(folder: string; slot: SlotNumber): string = folder / "game-" & $slot & ".save"
