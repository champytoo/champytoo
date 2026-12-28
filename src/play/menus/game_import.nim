## Let the player find a game that the original has saved, keep it among the port's own, and go on
## with it.

import std/options
import ../../original_saves/[original_folder, stored_games]
import ../../ui/[display, folder_pages, wording]
import folder_search, game_shelf, slots

const
  title = $importItem
  oldGame = "It was saved by version 2.81, which did not know the most that each club pays a " &
    "player. That begins anew. All else is as you left it."

proc keep(display: Display; shelf: GameShelf; folder: string; game: OriginalGame): bool =
  ## Put a game in a slot that the player chooses, and open it. False if nothing comes of it.
  let slots = shelf.readSlots
  let slot = display.chooseSlot(slots, "Where to Keep It ?", onlyUsed = false)
  if slot.isNone: return false
  let old = slots[slot.get]
  if old.isUsed and not display.confirm(warnOfLoss(title, old)): return false
  display.showBusy(Message(heading: title, text: "Importing <" & game.name & "> data",
                           isLine: true), noticeableTime)
  try: shelf.importGame(folder, game, slot.get)
  except SavedGameError as error:
    display.tell(Message(heading: title, title: game.name, text: error.msg))
    return false
  if game.version == some(version281):
    display.tell(Message(heading: title, title: game.name, text: oldGame))
  display.openGame(shelf, SavedGame(slot: slot), title)

proc lookForGames(games: seq[OriginalGame]): Finds =
  ## What the page of a folder with these games says.
  result = Finds(subtitle: "Choose a Folder",
    advice: "Look for the folder of Championship Manager 97/98 where you saved your game.")
  if games.len > 0:
    result.subtitle = "Choose a Saved Game"
    result.advice = "Choose the saved game to go on with."
  for game in games:
    let day = if game.date.isSome: game.date.get.shortDate else: ""
    result.rows.add FolderRow(name: game.name, note: day, isFind: true)

proc importGame*(display: Display; shelf: GameShelf): bool =
  ## True if there is a game now to go on with.
  display.search(FolderSearch(title: title, question: "Where Is Your Saved Game ?",
    places: shelf.listPlaces,
    prompt: "Please enter the folder with your saved game. ~ is your home folder",
    look: proc (folder: string): Finds = folder.listOriginalGames.lookForGames,
    take: proc (folder: string; row: int): bool =
      display.keep(shelf, folder, folder.listOriginalGames[row])))
