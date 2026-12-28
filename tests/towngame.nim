## A whole game of the port alone, with no original behind it, as far as there is one.

import std/[deques, os, sequtils, strutils]
import sim/games except Player
import ui/[bars, call_up, competition_menus, letters, main_menu as front_menu, squad, start_menu]
import countries, own_games, states, suites
from ui/player import PlayerAction
from player import computer, newFolder

const
  (englishLeague, slot, astonVilla, first) = (0, 1, 1, 0) ## places in lists
  usualName = "" ## the one that is there already
  lastLetterAway = "\b"
  creation = [startTargets[newGameItem], englishLeague, doneTarget, slot, astonVilla, yesTarget,
              doneTarget]
  names = [usualName, "Ada", "Lovelace"]
  firstNews = 9 ## more pages about what the competitions have planned
  pagesToMenu = 5 ## from the news that somebody is out of a squad
  dayNews = 4 ## pages until the menu opens again

func findPages(clicker: Clicker; text: string): seq[int] =
  ## Which pages said this. The words of a letter are drawn one by one.
  result = @[]
  for number, texts in clicker.texts:
    if text in texts.deduplicate(isSorted = true).join(" "): result.add number

proc saveInVain(folder: string): Played =
  ## Go on with the saved game, and try to save it when nobody may write to the folder. Go on again,
  ## and leave when they may.
  folder.playWith(newAutosave(folder / "autosave"), Random(state: 1),
    proc (clicker: Clicker; world: World) =
      clicker.numbers = [startTargets[restoreItem], ord(optionsItem)].toDeque
      clicker.decide = proc (clicker: Clicker) =
        folder.setFilePermissions({fpUserRead, fpUserExec})
        clicker.numbers = [ord(saveItem), doneTarget, noTarget, doneTarget, ord(goOnItem)].toDeque
        clicker.decide = proc (clicker: Clicker) =
          folder.setFilePermissions({fpUserRead, fpUserWrite, fpUserExec})
          clicker.leave
        clicker.click(clicker.numbers.popFirst))

suite "a game of the port alone":
  test "is created, looked at, saved and restored":
    let folder = newFolder()
    let game = folder.play(names, creation.toSeq & doneTarget.repeat(firstNews) & @[
      ord(squadsItem), first, nameTarget, ord(manage), doneTarget, doneTarget,
      ord(generalButton), doneTarget, ord(fixturesButton), doneTarget, doneTarget, doneTarget,
      ord(transfersItem), ord(playerSearch), first, doneTarget, doneTarget,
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
    check game.findPages("Reset").len == 1 # the search for players
    let restored = folder.play([], startTargets[restoreItem], slot, ord(squadsItem), first,
                               doneTarget, doneTarget, ord(goOnItem), doneTarget,
                               ord(optionsItem), ord(saveItem), yesTarget)
    check restored.findPages(" / 100%").len == 1 # the last of the results of the day
    check restored.findPages("Thursday 24th July 1997").len == 1
    check restored.findPages("Aston Villa Squad").len == 1

  test "goes on from day to day after one that was begun with the original":
    let folder = newFolder()
    folder.putGame(restore(mainMenu).readWorld, slot)
    let game = folder.play([], @[startTargets[restoreItem], ord(competitionsItem),
                           ord(internationalTopic), first, doneTarget, doneTarget, doneTarget,
                           ord(goOnItem)] & doneTarget.repeat(dayNews) &
                           @[ord(optionsItem), ord(saveItem), yesTarget])
    check game.findPages("Competition Info").len > 0
    check game.findPages("Wednesday 16th July 1997").len > 0
    check game.findPages("Sunday 20th July 1997").len == 1

  test "lets the person who leads a country decide who is in its squad":
    let folder = newFolder()
    let player = restore(mainMenu)
    player.computer.memory.leadCountry
    let world = player.readWorld
    folder.putGame(world, slot)
    discard folder.play([], @[
      startTargets[restoreItem], ord(squadsItem), first, nameTarget, ord(PlayerAction.callUp),
      ord(withdrawFromSquad), yesTarget] & doneTarget.repeat(pagesToMenu) &
      @[ord(optionsItem), ord(saveItem), yesTarget])
    let after = newGameStore(folder).restore(slot).game
    let england = world.game.findCountry
    check after.clubs[england].squadSize == world.game.clubs[england].squadSize - 1

  test "ends at the first menu":
    let start = newFolder().play([], startTargets[restoreItem], doneTarget, doneTarget)
    check start.findPages("No saved games exist").len == 1

  test "goes on when it cannot be saved, and says so":
    let folder = newFolder()
    folder.putGame(restore(mainMenu).readWorld, slot)
    let before = readFile(folder.saveOf(slot))
    let played = folder.saveInVain
    check played.clicker.findPages("The game could not be saved.").len == 1
    check played.wasClosed
    check readFile(folder.saveOf(slot)) == before

  test "is only created from a folder that has the files for it":
    let start = newFolder().play([lastLetterAway], startTargets[changeFolderItem], doneTarget,
                                 doneTarget)
    check start.findPages("The files of the game are not in").len == 1
