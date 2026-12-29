## The first menu, and what is decided about a game before it begins.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils]
import helpers/[invented_worlds, own_games, suites]
import app/[exchange, photos, window_display]
import io/[game_files, sealed_files, stored_values]
import sim/[games, random]
import sim/competitions/outcomes
import ui/[display, game_options, lettering, letters, menus, page, page_parts]
import world/game_store
from helpers/folders import newFolder

# --- The first menu ---
# The first menu of the port, before there is any game and with no copy of the original.

from sim/random as luck import nil

const
  currentFolder = 0 ## where to begin to look for the database
  homeOnly = 0 ## if there is no folder yet
  wantedName = when defined(windows): "My [old] games" else: "My [old] games?"
  firstRow = firstFolderTarget
  slot = 1

let
  typedOnly = homeOnly + 1 + listDrives().len ## if there is no folder yet
  typedFolder = typedOnly + 1

proc playFrom(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, leaves = false,
                         gameFolder = inventedFolder).clicker

proc playWithout(clicks: seq[int]; words: seq[string] = @[];
                 gameFolder = newFolder() / "no-game"; remembered: ref string = nil): Played =
  ## Click all this without a copy of the game.
  let folder = newFolder()
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (clicks.toDeque, words.toDeque)
    clicker.leaves = true
  proc remember(folder: string) =
    if remembered != nil: remembered[] = folder
  folder.playWith(newAutosave(folder / "autosave"), luck.Random(state: 1997), prepare,
                  gameFolder = gameFolder, remember = remember)

proc playAdding(folder, source: string): Played =
  ## Hear that there are no files in a folder, put those of another one there, and begin a game.
  proc prepare(clicker: Clicker; world: World) =
    clicker.numbers = [startTargets[newGameItem], doneTarget].toDeque
    clicker.words = newGameNames.toDeque
    clicker.decide = proc (clicker: Clicker) =
      if fileExists(folder / "PLAYERS.DB1"): clicker.leave
      else:
        copyDir(source, folder)
        clicker.numbers = newGameClicks.toDeque
        clicker.click(clicker.numbers.popFirst)
  let saves = newFolder()
  saves.playWith(newAutosave(saves / "autosave"), luck.Random(state: 1997), prepare,
                 gameFolder = folder)

proc countEnters(most: int): int =
  ## Press Enter on the first menu, up to so many times: how often was it still there for that?
  let (saves, count) = (newFolder(), new int)
  proc prepare(clicker: Clicker; world: World) =
    clicker.decide = proc (clicker: Clicker) =
      if count[] == most: clicker.leave
      else:
        inc count[]
        clicker.press
  discard saves.playWith(newAutosave(saves / "autosave"), luck.Random(state: 1997), prepare,
                         gameFolder = inventedFolder)
  count[]

suite "the first menu of the port":
  test "leads out of the program":
    let start = newFolder().playFrom([], startTargets[restoreItem], doneTarget, doneTarget)
    check start.findPages("No saved games exist").len == 1

  test "says which files a folder lacks":
    let start = newFolder().playFrom([], startTargets[changeFolderItem], currentFolder,
                                     firstRow + 1, doneTarget, doneTarget, doneTarget)
    check start.findPages("Use This Folder").len == 1
    check start.findPages("There are no files TMDATA.DB1, PLAYERS.DB1 and MGDATA.DB1").len == 1

  test "stays there when Enter is pressed":
    check countEnters(most = 2) == 2

suite "without a copy of the game":
  test "all of the first menu can be opened, and a new game says what it needs":
    var clicks: seq[int]
    for item in [newGameItem, restoreItem, deleteItem, changeFolderItem, bestManagersItem,
                 importItem]:
      clicks.add @[startTargets[item], doneTarget]
    let start = playWithout(clicks).clicker
    check start.findPages("There are no files TMDATA.DB1, PLAYERS.DB1 and MGDATA.DB1").len == 1
    check start.findPages("Choose <Change Directory>").len == 1
    check start.findPages("No saved games exist").len == 2

  test "a folder that the player goes to is used at once and remembered":
    let above = newFolder()
    let (before, wanted) = (above / "empty", above / wantedName)
    createDir(before)
    copyDir(inventedFolder, wanted)
    let remembered = new string
    let game = playWithout(@[startTargets[changeFolderItem], currentFolder, firstRow, firstRow + 2,
                             firstRow] & @newGameClicks, @newGameNames, before, remembered)
    check remembered[] == wanted
    check game.world.game.managers.len > 0
    check game.display.photos.has(Photo(file: "gen_3.pcx"))
    check game.clicker.typed == newGameNames # and no path

  test "a folder without the game changes nothing":
    let remembered = new string
    let start = playWithout(@[startTargets[changeFolderItem], currentFolder, doneTarget,
                              doneTarget],
                            gameFolder = newFolder(), remembered = remembered)
    check start.clicker.findPages("There are no files TMDATA.DB1").len == 1
    check start.clicker.findPages("Use This Folder").len == 0
    check remembered[] == ""

  test "the player's own folder is there to begin with":
    let start = playWithout(@[startTargets[changeFolderItem], homeOnly, doneTarget, doneTarget])
    check start.clicker.findPages("Folder Above").len == 1

  test "the path can be typed, however long it is":
    let folder = newFolder() / repeat("a long name ", 9) & "of a folder"
    copyDir(inventedFolder, folder)
    let remembered = new string
    discard playWithout(@[startTargets[changeFolderItem], typedOnly, firstRow], @[folder],
                        remembered = remembered)
    check remembered[] == folder

  test "the path that is typed begins with the current one":
    let before = newFolder()
    copyDir(inventedFolder, before / "database")
    let remembered = new string
    discard playWithout(@[startTargets[changeFolderItem], typedFolder, firstRow],
                        @[DirSep & "database"], before, remembered)
    check remembered[] == before / "database"

  test "files that the player adds meanwhile are found":
    let folder = newFolder()
    let game = folder.playAdding(inventedFolder)
    check game.clicker.findPages("There are no files TMDATA.DB1").len == 1
    check game.world.game.players.len > 0

# --- Options ---
# What is decided about a game before it begins.

const
  (wages, players) = (ord(fullBonuses), ord(allPlayers))
  usualPlayers = 5000
  optionsPage = startTargets[StartItem.choicesItem]
  look = [ord(optionsItem), ord(OptionsItem.choicesItem), doneTarget, ord(saveItem), yesTarget,
          doneTarget]
  (premierStandard, full, least) = (16, 4000.0, 100.0) ## rounded, as all wages are

proc play(folder: string; words: openArray[string]; clicks: seq[int]): Played =
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, leaves = false,
                         gameFolder = inventedFolder, skipsNews = true)

func raised(choices: set[GameChoice]; wage: float): float =
  ## By how much a title raises the wage of a player whose contract promises that.
  let (club, division, player) = (ClubId(0), CompetitionId(0), PlayerId(0))
  var game = Game(choices: choices)
  var random = Random(state: 1)
  game.today = some(Date(year: 1998, month: 5, day: 10))
  game.competitions.add Competition(standard: premierStandard, importance: 1)
  game.clubs.add Club(squadSize: 1)
  game.clubs[club].squad[0] = some(player)
  game.players.add Player(wage: wage, bonuses: {domesticTrophyBonus},
                          born: Date(year: 1970, month: 1, day: 1))
  discard game.succeed(club, division, title, random)
  game.players[player].wage - wage

suite "the rises of wages after a success":
  test "are the least there is, as in the original, if nobody wants them otherwise":
    check raised({}, 10_000) == least
    check raised({}, 10) == least

  test "follow the standard of the competition, but not beyond three times the wage":
    check raised({fullBonuses}, 10_000) == full
    check raised({fullBonuses}, 1_000) == 3_000
    check raised({fullBonuses}, 10) == least

suite "the options of a game":
  test "are decided before it begins, shown in it, and saved with it":
    let folder = newFolder()
    let game = folder.play(newGameNames, @[optionsPage, wages, players, doneTarget] &
                                         @newGameClicks & @look)
    check game.clicker.findPages("This is for new games").len == 3 # before and after each click
    check game.clicker.findPages("decided before the game began").len == 1
    check game.world.game.choices == {fullBonuses, allPlayers}
    check game.world.game.players.len > usualPlayers
    check restore(folder.saveOf(slot)).game.choices == {fullBonuses, allPlayers}

  test "are as in the original at first":
    let game = newFolder().play(newGameNames, @newGameClicks & @look)
    check game.world.game.choices == {}
    check game.world.game.players.len == usualPlayers

  test "stay for the next new game, but do not change one that was begun":
    let folder = newFolder()
    discard folder.play(newGameNames, @newGameClicks & @look)
    let later = folder.play([], @[optionsPage, wages, doneTarget, startTargets[restoreItem], slot] &
                            @look)
    check later.world.game.choices == {}
    let store = newGameStore(folder)
    store.open(openOfficial(inventedFolder))
    check store.choices == {fullBonuses}

type OldPreference {.pure.} = enum
  screenFades, crtLook ## The look of a CRT could only be on or off once.

suite "the preferences of a player":
  const (fades, colored) = (firstPreferenceTarget + ord(screenFades),
                            firstPreferenceTarget + ord(skillColors))

  test "change on the same page before a game and in it, and stay for all games":
    let folder = newFolder()
    let first = folder.play(newGameNames, @[optionsPage, fades, colored, speedTarget, doneTarget] &
                                   @newGameClicks & @look)
    check first.display.preferences == {screenFades, skillColors}
    check first.display.matchSpeed == threefoldSpeed
    check first.world.game.choices == {}
    let second = folder.play([], @[startTargets[restoreItem], slot, ord(optionsItem),
                                   ord(OptionsItem.choicesItem), fades, doneTarget,
                                   ord(saveItem), yesTarget, doneTarget])
    check second.display.preferences == {skillColors}
    check second.display.matchSpeed == threefoldSpeed
    check newGameStore(folder).preferences == {skillColors}

  test "tell the window at once how to look like a CRT, and also after the next start":
    let folder = newFolder()
    proc findEffects(clicks: varargs[int]): CrtEffects =
      ## When this was clicked, and then the window closed.
      let played = folder.playUntilClosed(newAutosave(folder / "autosave"), [], clicks,
                                          gameFolder = inventedFolder)
      played.clicker.exchange.readPage.crtEffects
    var own = classicEffects
    (own[glow], own[softness]) = (highEffect, noEffect)
    check findEffects(optionsPage) == classicEffects
    check findEffects(optionsPage, crtTarget, noLook.targetOf) == noEffects
    check findEffects(optionsPage) == noEffects
    check findEffects(optionsPage, crtTarget, customLook.targetOf, glow.targetOf(highEffect),
                      softness.targetOf(noEffect), doneTarget) == own
    check findEffects(optionsPage, crtTarget, classicLook.targetOf) == classicEffects
    check findEffects(optionsPage, crtTarget, customLook.targetOf) == own

  test "only let the effects of the player's own look of a CRT be changed":
    let lettering = readGameFonts().measure
    for look in CrtLook:
      let page = crtPage(lettering, Game(), CrtSettings(look: look))
      let numbers = page.targets.mapIt(it.number)
      check (softness.targetOf(highEffect) in numbers) == (look == customLook)

  test "are as usual if their file is damaged":
    let folder = newFolder()
    newGameStore(folder).keepPreferences(
      Display(preferences: {screenFades}, matchSpeed: sixfoldSpeed, crt: CrtSettings(look: noLook)))
    check newGameStore(folder).preferences == {screenFades}
    check newGameStore(folder).matchSpeed == sixfoldSpeed
    check newGameStore(folder).crt.look == noLook
    for name in ["preferences", "match-speed", "crt-look"]: writeFile(folder / name, "nothing")
    let store = newGameStore(folder)
    check store.preferences == {}
    check store.matchSpeed == normalSpeed
    check store.crt == CrtSettings() and store.crt.effects == classicEffects

  test "are still there if the file also has one that is gone":
    let folder = newFolder()
    writeFile(folder / "preferences", seal(toStored({OldPreference.screenFades,
                                                    OldPreference.crtLook}),
                                           "ChampyToo preferences\n", version = 1))
    check newGameStore(folder).preferences == {screenFades}

  test "are still there after the version that first kept them":
    # Each kind of file began with its own words then.
    let folder = newFolder()
    writeFile(folder / "preferences",
              seal(toStored({screenFades}), "ChampyToo preferences\n", version = 1))
    writeFile(folder / "match-speed",
              seal(toStored(sixfoldSpeed), "ChampyToo match speed\n", version = 1))
    writeFile(folder / "game-options",
              seal(toStored({fullBonuses}), "ChampyToo game options\n", version = 1))
    let store = newGameStore(folder)
    store.open(openOfficial(inventedFolder))
    check store.preferences == {screenFades}
    check store.matchSpeed == sixfoldSpeed
    check store.choices == {fullBonuses}
