## A whole game of the port alone, with no original behind it, as far as there is one.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils]
import sim/managers/manager_years
import sim/teams/team_kinds
import ui/[letters, menus, national_squads, page_parts, squad, wording]
import invented_worlds, own_games, suites
import world/player_facts
import ui/menus as front_menu
from ui/player import PlayerAction
from folders import newFolder

const
  (englishLeague, slot, first) = (0, 1, 0) ## places in lists
  usualName = "" ## the one that is there already
  names = [usualName, "Ada", "Lovelace"]
  pagesToMenu = 5 ## from the news that somebody is out of a squad

func findChoice(world: World): tuple[place: int, name: string] =
  ## The first club of the Premier League in the list that new managers choose from.
  let premier = world.clubsOf(englishPremier)
  for place, team in world.game.listTeams(world.game.requestVacantTeam(number = 1)):
    if team in premier: return (place, world.game.clubs[team].longName)
  raise newException(KeyError, "nobody can lead a club of the Premier League")

func findOpponent(world: World): string =
  ## Whom the club of the first person meets next.
  let club = world.game.managers[world.game.humans[HumanId(0)].manager].club.get
  let teams = world.findNextMatch(club, world.game.today.get).get.teams
  world.game.clubs[if teams[homeSide] == club: teams[awaySide] else: teams[homeSide]].longName

proc saveInVain(folder: string): Played {.used.} =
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
        clicker.click(clicker.numbers.popFirst),
    gameFolder = inventedFolder)

proc playInvented(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  ## Until the program ends. News that comes before the next thing to click is only read.
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, leaves = false,
                         skipsNews = true, gameFolder = inventedFolder).clicker

suite "a game of the port alone":
  test "is created, looked at, saved and restored":
    let (folder, (place, club)) = (newFolder(), newInventedWorld().findChoice)
    let game = folder.playInvented(names, @[
      startTargets[newGameItem], englishLeague, doneTarget, slot, place, yesTarget, doneTarget,
      ord(squadsItem), first, nameTarget, ord(manage), doneTarget, doneTarget,
      ord(generalButton), doneTarget, ord(fixturesButton), doneTarget, doneTarget, doneTarget,
      ord(transfersItem), ord(playerSearch), first, doneTarget, doneTarget,
      ord(goOnItem), ord(optionsItem), ord(saveItem), yesTarget])
    check game.findPages("Player #1 to manage $# ?" % club).len == 1
    check game.findPages(club & " Squad").len == 4
    check game.findPages("Asking Price").len == 1 # among what can be done about the player
    check game.findPages(club & " Info").len == 1
    check game.findPages(club & " Fixtures").len == 1
    check game.findPages("Season 1997/8").len == 1
    check game.findPages("Charity Shield").len == 1
    check game.findPages(newGameStore(folder).restore(slot).findOpponent).len > 0
    check game.findPages("Wednesday 23rd July 1997").len == 1
    check game.findPages("Reset").len == 1 # the search for players
    let restored = folder.playInvented([], startTargets[restoreItem], slot, ord(squadsItem), first,
                               doneTarget, doneTarget, ord(goOnItem),
                               ord(optionsItem), ord(saveItem), yesTarget)
    check restored.findPages(" / 100%").len == 1 # the last of the results of the day
    let last = newGameStore(folder).restore(slot).game
    check last.today.get > Date(year: 1997, month: 7, day: 23)
    check restored.findPages(last.weekday.describeLong(last.today.get)).len == 1
    check restored.findPages(club & " Squad").len == 1

  test "lets the person who leads a country decide who is in its squad":
    let folder = newFolder()
    let world = newSharedWorld()
    let england = world.game.specialNations[theEnglish].get
    world.game.clubs[england].manager = some(world.game.humans[HumanId(0)].manager)
    folder.putGame(world, slot, inventedFolder)
    discard folder.playInvented([], @[
      startTargets[restoreItem], ord(squadsItem), first, nameTarget, ord(PlayerAction.callUp),
      ord(withdrawFromSquad), yesTarget] & doneTarget.repeat(pagesToMenu) &
      @[ord(optionsItem), ord(saveItem), yesTarget])
    let after = newGameStore(folder).restore(slot).game
    check after.clubs[england].squadSize == world.game.clubs[england].squadSize - 1

  when not defined(windows): # where nobody can forbid writing to a folder as easily
    test "goes on when it cannot be saved, and says so":
      let folder = newFolder()
      folder.putGame(newSharedWorld(), slot, inventedFolder)
      let before = readFile(folder.saveOf(slot))
      let played = folder.saveInVain
      check played.clicker.findPages("The game could not be saved.").len == 1
      check played.wasClosed
      check readFile(folder.saveOf(slot)) == before
