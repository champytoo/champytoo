## What is decided about a game before it begins.
##
## Needs nothing of the original.

import std/[options, os]
import app/exchange
import sim/[games, random]
import sim/competitions/outcomes
import ui/[display, game_options, letters, menus, page_parts]
import world/game_store
import io/[game_files, sealed_files, stored_values]
import invented_files, own_games, suites
from folders import newFolder

const
  (englishLeague, slot, someClub, wages) = (0, 1, 1, ord(fullBonuses))
  optionsPage = startTargets[StartItem.choicesItem]
  creation = [startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yesTarget,
              doneTarget]
  look = [ord(optionsItem), ord(OptionsItem.choicesItem), doneTarget, ord(saveItem), yesTarget]
  names = ["", "Ada", "Lovelace"]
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
    let game = folder.play(names, @[optionsPage, wages, doneTarget] & @creation & @look)
    check game.clicker.findPages("This is for new games").len == 2 # before and after the click
    check game.clicker.findPages("decided before the game began").len == 1
    check game.world.game.choices == {fullBonuses}
    check restore(folder.saveOf(slot)).game.choices == {fullBonuses}

  test "are as in the original at first":
    let game = newFolder().play(names, @creation & @look)
    check game.world.game.choices == {}

  test "stay for the next new game, but do not change one that was begun":
    let folder = newFolder()
    discard folder.play(names, @creation & @look)
    let later = folder.play([], @[optionsPage, wages, doneTarget, startTargets[restoreItem], slot] &
                            @look)
    check later.world.game.choices == {}
    let store = newGameStore(folder)
    store.open(openOfficial(inventedFolder))
    check store.choices == {fullBonuses}

suite "the preferences of a player":
  const (fades, colored) = (firstPreferenceTarget + ord(screenFades),
                            firstPreferenceTarget + ord(skillColors))

  test "change on the same page before a game and in it, and stay for all games":
    let folder = newFolder()
    let first = folder.play(names, @[optionsPage, fades, colored, speedTarget, doneTarget] &
                                   @creation & @look)
    check first.display.preferences == {screenFades, skillColors} + usualPreferences
    check first.display.matchSpeed == threefoldSpeed
    check first.world.game.choices == {}
    let second = folder.play([], @[startTargets[restoreItem], slot, ord(optionsItem),
                                   ord(OptionsItem.choicesItem), fades, doneTarget,
                                   ord(saveItem), yesTarget])
    check second.display.preferences == {skillColors} + usualPreferences
    check second.display.matchSpeed == threefoldSpeed
    check newGameStore(folder).preferences == {skillColors} + usualPreferences

  test "tell the window at once whether it is to look like a CRT, and also after the next start":
    let folder = newFolder()
    proc hasCrtLook(clicks: varargs[int]): bool =
      ## When this was clicked, and then the window closed.
      let played = folder.playUntilClosed(newAutosave(folder / "autosave"), [], clicks,
                                          gameFolder = inventedFolder)
      played.clicker.exchange.readPage.hasCrtLook
    const crt = firstPreferenceTarget + ord(crtLook)
    check hasCrtLook(optionsPage)
    check not hasCrtLook(optionsPage, crt)
    check not hasCrtLook(optionsPage)
    check hasCrtLook(optionsPage, crt)

  test "are as usual if their file is damaged":
    let folder = newFolder()
    newGameStore(folder).keepPreferences({screenFades}, sixfoldSpeed)
    check newGameStore(folder).preferences == {screenFades}
    check newGameStore(folder).matchSpeed == sixfoldSpeed
    for name in ["preferences", "match-speed"]: writeFile(folder / name, "nothing")
    check newGameStore(folder).preferences == usualPreferences
    check newGameStore(folder).matchSpeed == normalSpeed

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
