## The saved games, and what it takes to begin a new one or to go on with one of them.
##
## `src/offices/` does this; in the tests the original can.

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
  GameVersion* = enum
    ## Of the original, as it names itself.
    version281 = "2.81", version293 = "2.93"
  OriginalGame* = object
    ## A game that one of them has saved.
    program*: OriginalProgram
    version*: Option[GameVersion] ## none if it is another one, whose games nobody can read
    slot*: int
    name*: string ## as the player called it
    date*: Option[Date] ## the day in the game, if it can be told
  Place* = object
    ## Where the player may have games of the original.
    name*: string ## in a few words
    folder*: string
  FolderContents* = object
    ## What the player can choose in a folder.
    folder*: string ## its full path
    games*: seq[OriginalGame]
    folders*: seq[string] ## the paths of those in it
  LoadingStep* = enum
    ## What is done for a new game, in this order, as the player is told.
    loadCompetitions = "Loading Competition Data", loadTeams = "Loading Team Data"
    loadPlayers = "Loading Player Data", loadManagers = "Loading Manager Data"
    loadNames = "Extra Names", loadFacts = "Match Facts", loadClubHistories = "Club Histories"
    loadPlayerHistories = "Player Histories", loadManagerHistories = "Manager Histories"
    loadCommentary = "Match Commentary", beginGame = "Initializing Game"

const emptySteps* = {loadFacts, loadClubHistories, loadManagerHistories, loadCommentary}
  ## The original makes files then, for which a game here has no need. So the player is not told.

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

method additions*(shelf: GameShelf): set[StartItem] {.base, gcsafe.} = {}
  ## What the first menu offers beyond what the original did.

method readFolder*(shelf: GameShelf): string {.base, gcsafe.} =
  ## Where the files of the game are.
  fail()

method missingFiles*(shelf: GameShelf; folder: string): seq[string] {.base, gcsafe.} = @[]
  ## Which files a folder lacks for a new game to be made from it.

method changeFolder*(shelf: GameShelf; folder: string) {.base, gcsafe.} =
  ## Take the files of the game from this folder from now on.
  fail()

method readSlots*(shelf: GameShelf): Slots {.base, gcsafe.} =
  fail()

method describeAutosave*(shelf: GameShelf): Option[string] {.base, gcsafe.} = none(string)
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

method readChoices*(shelf: GameShelf): set[GameChoice] {.base, gcsafe.} = {}
  ## What was decided about the next new game.

method keepChoices*(shelf: GameShelf; choices: set[GameChoice]) {.base, gcsafe.} =
  fail()

method beginLoading*(shelf: GameShelf; isNew: bool) {.base, gcsafe.} =
  fail()

method load*(shelf: GameShelf; slot: SlotNumber; step: LoadingStep) {.base, gcsafe.} =
  ## Do one step for a new game.
  fail()

method restore*(shelf: GameShelf; slot: SlotNumber) {.base, gcsafe.} =
  ## Load a saved game. Raises a `SavedGameError` if that is not possible.
  fail()

method listPlaces*(shelf: GameShelf): seq[Place] {.base, gcsafe.} =
  ## Where to look for games of the original first; none if they cannot be imported.
  @[]

method look*(shelf: GameShelf; folder: string): Option[FolderContents] {.base, gcsafe.} =
  ## What is in a folder, if there is such a one. A `~` at its beginning is the player's own.
  fail()

method importGame*(shelf: GameShelf; folder: string; game: OriginalGame; into: SlotNumber)
                  {.base, gcsafe.} =
  ## Keep one of them in a slot, from where it can be restored. The folder stays as it is. Raises a
  ## `SavedGameError` if that is not possible.
  fail()

method delete*(shelf: GameShelf; slot: SlotNumber) {.base, gcsafe.} =
  ## Delete a saved game, and give its slot this name.
  fail()
