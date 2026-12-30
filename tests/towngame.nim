## Whole games of the port alone, with no original behind them.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils]
import helpers/[displays, invented_worlds, own_games, roaming, suites]
import play/doors
import play/days/[everybody, player_days]
import sim/managers/manager_years
import sim/players/injuries
import sim/teams/[squads, team_kinds]
import ui/[bids, lettering, letters, menus, national_squads, page_parts, squad, wording]
import world/player_facts
import sim/random as luck
import ui/menus as front_menu
from ui/player import PlayerAction
from helpers/folders import newFolder

# --- A game ---
# A whole game of the port alone, with no original behind it, as far as there is one.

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
      ord(goOnItem)] & @saveAndQuit)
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
                               ord(optionsItem), ord(saveItem), yesTarget, doneTarget)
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
      @saveAndQuit)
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

# --- Led matches ---
# The first matches of a team that a person leads in a game of the port alone. From the same world
# a match has to go the same way again, whatever the program has done before.

const
  ableOnes = 8 ## one of them is lent out
  longInjury = 100 ## days

func hasPlayedTwice(world: World): bool =
  let team = world.findLed
  team.isSome and world.ownMatches(team.get) == 2

proc injureAllBut(game: var Game; club: ClubId; count: int) =
  ## Fill the squad of a club, so that nobody is made up for it, and injure all but so many.
  for id in game.players.ids:
    if game.clubs[club].squadSize == fullSquad: break
    if game.players[id].club != game.freeTransfer: continue
    game.players[id].club = some(club)
    game.enterSquad(club, id)
  for i in count ..< fullSquad:
    template player: untyped = game.players[game.clubs[club].squad[i].get]
    (player.injury, player.daysInjured) = (high(Injury), longInjury)

suite "matches of the port alone":
  test "go the same way again from the same world":
    let before = World()
    let first = newFolder().playFirst(newGameNames, newGameClicks, before, hasPlayedTwice,
                                      gameFolder = inventedFolder)
    first.compare(before.playAgain(hasPlayedTwice, gameFolder = inventedFolder), before)

  test "begin with a word on how to select a player for whoever has selected nobody":
    let folder = newFolder()
    let game = folder.playWith(newAutosave(folder / "autosave"), Random(state: 1),
      proc (clicker: Clicker; world: World) =
        (clicker.numbers, clicker.words) = (newGameClicks.toDeque, newGameNames.toDeque)
        clicker.decide = proc (clicker: Clicker) =
          if clicker.findPages("You have not selected any.").len > 0: clicker.leave
          elif clicker.isAtMenu: clicker.click(ord(goOnItem))
          else: clicker.click([doneTarget, acceptTarget, noTarget].filterIt(clicker.has(it))[0]),
      gameFolder = inventedFolder)
    check game.clicker.findPages("You have not selected any. To select a player,").len == 1

  test "are not played by a team that is too small, whoever its manager names":
    let folder = newFolder()
    let world = newSharedWorld()
    let club = world.findLed.get
    world.game.injureAllBut(club, ableOnes)
    template lentOut: untyped = world.game.players[world.game.clubs[club].squad[0].get]
    let borrower = ClubId(if club == ClubId(0): 1 else: 0)
    (lentOut.isOnLoan, lentOut.loanClub) = (true, some(borrower))
    folder.putGame(world, slot, inventedFolder)
    let game = folder.playWith(newAutosave(folder / "autosave"), Random(state: 1),
      proc (clicker: Clicker; world: World) =
        clicker.numbers = restoring.toDeque
        clicker.decide = proc (clicker: Clicker) =
          if clicker.findPages("The match cannot be played").len > 0: clicker.leave
          elif clicker.isAtMenu: clicker.click(ord(goOnItem))
          else: clicker.click([doneTarget, acceptTarget, noTarget].filterIt(clicker.has(it))[0]),
      gameFolder = inventedFolder)
    check game.clicker.findPages("Only seven of your players can play today").len == 1
    check game.clicker.findPages("You have not selected any.").len == 0

# --- Watched matches ---
# Matches of others that somebody watches in the middle of a season, in a game of the port alone.

const
  seenMatches = 4
  october = Date(year: 1997, month: 10, day: 1)

func countSeen(world: World): int = world.reports.countIt(it.match.showing == wholeMatch)

func hasSeen(world: World): bool = world.countSeen >= seenMatches

suite "watched matches of the port alone":
  test "go the same way again from the same world":
    let (world, before, folder) = (newWorldOn(october), World(), newFolder())
    world.letJoin(world.clubsOf(englishPremier)[0])
    folder.putGame(world, slot, inventedFolder)
    let first = folder.playFirst([], restoring, before, hasSeen, isWatching = true, inventedFolder)
    first.compare(before.playAgain(hasSeen, isWatching = true, inventedFolder), before)

# --- Clicking anything ---
# Clicking anything in games of the port alone, with the window closed now and then. Nothing may
# crash or lead nowhere, and nothing may be lost.
#
# `ROAM=20-40` in the environment takes these seeds, and more clicks for each.

const
  allLeagues = [@[0], @[1, 4, 8], @[2, 3, 5]]
  months = [(1997, 8), (1998, 7), (1997, 12), (1998, 6), (1998, 3)]
  fewClicks = 60
  manyClicks = 600
  usualSeeds = "2-3" # with three leagues, and with one

iterator seeds(): tuple[seed, clicks: int] =
  let chosen = getEnv("ROAM", usualSeeds).split('-')
  let clicks = if existsEnv("ROAM"): manyClicks else: fewClicks
  for seed in chosen[0].parseInt .. chosen[^1].parseInt: yield (seed, clicks)

proc tell(roamer: Roamer; seed: int) =
  ## Say how far somebody came. There is no game if they stopped at the first menu.
  if existsEnv("ROAM"): echo seed, ": ", roamer.world.game.today

suite "walks through a game of the port alone":
  test "lead to no crash and to no page without a way out in new games":
    for (seed, clicks) in seeds():
      let leagues = allLeagues[seed mod allLeagues.len]
      roam(seed, clicks, leagues, gameFolder = inventedFolder).tell(seed)

  test "do so neither with managers in the middle of talks nor later in the season":
    roam(1, fewClicks, [], newSharedWorld(), inventedFolder).tell(1)
    for (seed, clicks) in seeds():
      let (year, month) = months[seed mod months.len]
      let world = newWorldOn(Date(year: year, month: month, day: 1))
      roam(seed, clicks, [], world, inventedFolder).tell(seed)

# --- Weeks of play ---
# Somebody plays for weeks: the program must not take more and more memory.

const
  restoring = [startTargets[restoreItem], slot]
  viewControl = 1 ## of the page of a team
  visits = 5 ## to a team on each day
  days = 20
  settled = 5 ## days after which everything has been used once
  mostGrowth = 5_000_000 ## bytes. The copy for the autosave grows by two million.

proc measureRest(world: World): int =
  ## How many bytes are used by all but the world, which grows with its reports of matches.
  GC_fullCollect()
  let used = getOccupiedMem()
  let copy = World()
  copy[] = world[]
  used - (getOccupiedMem() - used)

proc visitTeam(clicker: Clicker) =
  ## Look at a team from the main menu, and come back.
  for number in [ord(squadsItem), viewControl, doneTarget, doneTarget]:
    clicker.numbers.addLast number

proc playDays(world: World): seq[int] =
  ## Lead a team, and look at pages on each day. Returns how much memory was used on each.
  let folder = newFolder()
  folder.putGame(world, slot, inventedFolder)
  let leader = Leader()
  var used: seq[int]
  var hasVisited = false
  discard folder.playWith(newAutosave(folder / "autosave"), luck.Random(state: 1997),
    proc (clicker: Clicker; world: World) =
      (clicker.numbers, clicker.watchesFast) = (restoring.toDeque, true)
      clicker.decide = proc (clicker: Clicker) =
        if clicker.isAtMenu:
          hasVisited = not hasVisited
          if hasVisited:
            for _ in 1 .. visits: clicker.visitTeam
            return
          clicker.texts.setLen 0 # the program does not remember these
          used.add world.measureRest
        if used.len == days: clicker.leave else: leader.lead(clicker, world),
    gameFolder = inventedFolder)
  used

suite "a long game":
  test "frees all that the players need for a day":
    const (mostRest, days) = (10_000, 10) # bytes; it was twice as much on each day
    let world = newWorldOn(october)
    let (people, doors) = (world.newPeople(newQuietDisplay(readGameFonts().measure)), newDoors())
    people.letPlayersLive(doors)
    let before = world.measureRest
    for _ in 1 .. days: people.letPlayersLive(doors)
    check world.measureRest - before < mostRest

  test "takes no more memory for what is over":
    let world = newWorldOn(october)
    world.letJoin(world.clubsOf(englishPremier)[0])
    let used = world.playDays
    check used.len == days
    check used[^1] - used[settled] < mostGrowth
