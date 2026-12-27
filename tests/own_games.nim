## Playing a whole game of the port alone, by a list of clicks.

import std/[deques, options, os]
import app/[exchange, photos, window_display]
import host/hosted_world
import io/[game_files, official_files]
import offices/own_game
import sim/random
import ui/[game_fonts, start_menu]
import world/[game_store, worlds]
import clickers
from player import close, computer, gameFolder
export clickers, game_store, newAutosave, worlds

type Played* = object
  ## What was seen of a game, and what became of it.
  clicker*: Clicker
  world*: World
  display*: DisplayState ## at the end
  wasClosed*: bool ## The program did not end by itself.

proc playUntilClosed*(folder: string; autosave: Autosave; words: openArray[string];
                      clicks: openArray[int]; wanders = 0; leaves = true): Played =
  ## Type and click all this, and so many things at random, and then close the window.
  let (files, exchange, luck) = (openGameFiles(gameFolder), newExchange(), Random(state: 1997))
  let clicker = newClicker(exchange)
  clicker.numbers = clicks.toDeque
  clicker.words = words.toDeque
  (clicker.wanders, clicker.leaves) = (wanders, leaves)
  let display = newWindowDisplay(exchange, clicker, newPhotos(files, luck),
                                 files.readGameFonts.measure)
  let game = display.newOwnGame(gameFolder, folder, luck, autosave)
  result = Played(clicker: clicker, world: game.world)
  try: game.play
  except PlayerLeft: result.wasClosed = true
  result.display = display.state
  doAssert clicker.numbers.len == 0, "the program ended too soon"

proc play*(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  ## Type and click all this from the first menu on, until the program ends. Returns what was seen.
  folder.playUntilClosed(newAutosave(folder / "autosave", resumes = false), words, clicks,
                         leaves = false).clicker

proc putGame*(folder: string; world: World; slot: SlotNumber) =
  ## Let a game be the only saved one.
  let store = newGameStore(folder)
  store.open(openOfficial(gameFolder))
  store.slot = some(slot)
  store.name(slot, "From the original")
  store.save(world)

func saveOf*(folder: string; slot: SlotNumber): string = folder / "game-" & $slot & ".save"

proc readWorld*(player: player.Player): World =
  ## The world of the original, which is not needed any more.
  result = player.computer.readWorld
  player.close
