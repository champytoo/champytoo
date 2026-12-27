## The saved games, and what it takes to begin a new one or to go on with one of them.
##
## As long as the original is there, it does this.

import std/options
import ../sim/[calendar, games]
import ../ui/start_menu
export start_menu

type
  GameShelf* = ref object of RootObj
  SavedGameError* = object of CatchableError
    ## A saved game cannot be opened. The text is for the player.
  OriginalProgram* = enum
    ## The two programs of the original, by how the names of the files end that they save: for
    ## computers with 16 megabytes of memory and for those with 8.
    sixteenMegabytes = "s16", eightMegabytes = "s8"
  OriginalGame* = object
    ## A game that one of them has saved.
    program*: OriginalProgram
    slot*: int
    name*: string ## as the player called it
    date*: Option[Date] ## the day in the game, if it can be told
  LoadingStep* = enum
    ## What is done for a new game, in this order, as the player is told.
    loadCompetitions = "Loading Competition Data", loadTeams = "Loading Team Data"
    loadPlayers = "Loading Player Data", loadManagers = "Loading Manager Data"
    loadNames = "Extra Names", loadFacts = "Match Facts", loadClubHistories = "Club Histories"
    loadPlayerHistories = "Player Histories", loadManagerHistories = "Manager Histories"
    loadCommentary = "Match Commentary", beginGame = "Initializing Game"

proc fail() {.noreturn.} = raise newException(CatchableError, "there are no saved games here")

method beginStart*(shelf: GameShelf) {.base, gcsafe.} =
  ## The program begins, and there is no game yet.
  fail()

method readShared*(shelf: GameShelf) {.base, gcsafe.} =
  ## Read what belongs to no single game, such as the names of the saved ones.
  fail()

method endStart*(shelf: GameShelf) {.base, gcsafe.} =
  ## A game is there now, and can be played.
  fail()

method readFolder*(shelf: GameShelf): string {.base, gcsafe.} =
  ## Where the files of the game are.
  fail()

method changeFolder*(shelf: GameShelf; folder: string) {.base, gcsafe.} =
  fail()

method readSlots*(shelf: GameShelf): Slots {.base, gcsafe.} =
  fail()

method describeAutosave*(shelf: GameShelf): Option[string] {.base, gcsafe.} = discard
  ## What the player can go on with beside the saved games, if there is anything.

method restoreAutosave*(shelf: GameShelf) {.base, gcsafe.} =
  ## Go on with it. Raises a `SavedGameError` if that is not possible.
  fail()

method choose*(shelf: GameShelf; slot: Option[SlotNumber]) {.base, gcsafe.} =
  ## All that is saved from now on goes to this slot.
  fail()

method nameSlot*(shelf: GameShelf; slot: SlotNumber; name: string) {.base, gcsafe.} =
  ## Give a slot another name. It lasts from the next save on.
  fail()

method keepLeagues*(shelf: GameShelf; leagues: set[Country]) {.base, gcsafe.} =
  ## These leagues will be played in the new game.
  fail()

method beginLoading*(shelf: GameShelf; isNew: bool) {.base, gcsafe.} =
  fail()

method load*(shelf: GameShelf; slot: SlotNumber; step: LoadingStep) {.base, gcsafe.} =
  ## Do one step for a new game.
  fail()

method restore*(shelf: GameShelf; slot: SlotNumber) {.base, gcsafe.} =
  ## Load a saved game. Raises a `SavedGameError` if that is not possible.
  fail()

method listOriginalGames*(shelf: GameShelf; folder: string): seq[OriginalGame] {.base, gcsafe.} =
  ## The games that the original has saved in a folder.
  fail()

method importGame*(shelf: GameShelf; folder: string; game: OriginalGame; into: SlotNumber)
                  {.base, gcsafe.} =
  ## Keep one of them in a slot, from where it can be restored. The folder stays as it is. Raises a
  ## `SavedGameError` if that is not possible.
  fail()

method delete*(shelf: GameShelf; slot: SlotNumber) {.base, gcsafe.} =
  ## Delete a saved game, and give its slot this name.
  fail()
