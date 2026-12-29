## A game that ends without being saved can go on from its last quiet moment, if the player chooses
## so. There is no original behind these games.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils, times]
import app/exchange
import sim/random
import sim/transfers/deals
import ui/[bids, letters, menus, page_parts]
import differences, invented_worlds, own_games, suites
from folders import newFolder

const
  slot = 1
  restoreGame = startTargets[restoreItem]
  name = "Autosave"
  bidders = 3 ## for each player whom somebody wants
  wanted = 7 ## players of each club

proc newDealing(seed: int): World =
  ## Several persons in the main menu, and clubs that want many players, also theirs.
  result = newSharedWorld()
  let (clubs, today) = (result.clubsOf(englishPremier)[0 .. bidders], result.game.today.get)
  var random = Random(state: uint32(seed))
  for seller in clubs:
    for place in 0 ..< wanted:
      let player = result.game.clubs[seller].squad[place * bidders].get
      var deal = openDeal(player, worth = 0, isByPerson = true, random)
      for club in clubs:
        if club == seller: continue
        var bid = openBid(club, unlisted, today)
        bid.answer = some(considered)
        bid.value = float(random.below(60) * 50_000)
        deal.bids.add bid
      result.deals.add deal

proc newFolderWith(world: World): string =
  result = newFolder()
  result.putGame(world, slot, inventedFolder)

proc start(folder: string; clicks: varargs[int]): Played =
  ## Start the program, click all this and close the window.
  folder.playUntilClosed(newAutosave(folder / "autosave", pause = DurationZero), [], clicks,
                         gameFolder = inventedFolder)

proc offers(folder: string): bool =
  ## Is the autosave one of the games to choose from?
  name in folder.start(restoreGame).clicker.texts[^1].join(" ")

func hasMenu(clicker: Clicker): bool =
  clicker.exchange.readControls.anyIt(it.number == ord(goOnItem)) and
    clicker.exchange.readControls.anyIt(it.number == ord(optionsItem))

func endsWith(all, last: seq[string]): bool =
  all.len >= last.len and all[^last.len .. ^1] == last

proc checkSamePage(again, first: Played; earlier = 0) =
  ## Before the page there is another now, which says that a game is restored. The first time so
  ## many texts were from earlier.
  check again.clicker.texts[^1].endsWith(first.clicker.texts[^1][earlier .. ^1])

suite "the autosave of the port alone":
  test "goes on in the main menu as it was left there":
    let folder = newFolderWith(newDealing(3))
    var days = 0
    let first = folder.playWith(newAutosave(folder / "autosave"), Random(state: 1),
      proc (clicker: Clicker; world: World) =
        clicker.numbers = [restoreGame, ord(goOnItem)].toDeque
        clicker.decide = proc (clicker: Clicker) =
          if clicker.hasMenu:
            inc days
            clicker.leave
          else:
            let numbers = clicker.exchange.readControls.mapIt(it.number)
            clicker.click(if doneTarget in numbers: doneTarget
                          elif refuseTarget in numbers: refuseTarget
                          else: yesTarget),
      gameFolder = inventedFolder)
    check days == 1
    let again = folder.start(restoreGame, autosaveTarget)
    again.checkSamePage(first, earlier = 1) # The new date is written before the menu opens.
    check again.world.game.today == first.world.game.today
    first.world.lastSave = again.world.lastSave # the four weeks begin anew with each start
    check findDifference(first.world[], again.world[]) == ""

  test "goes on in the middle of a day":
    let folder = newFolderWith(newDealing(3))
    let first = folder.start(restoreGame, ord(goOnItem))
    check not first.clicker.hasMenu
    let again = folder.start(restoreGame, autosaveTarget)
    again.checkSamePage(first)

  test "is one more choice beside the player's own save":
    let folder = newFolderWith(newDealing(3))
    let before = readFile(folder.saveOf(slot))
    discard folder.start(restoreGame, ord(goOnItem))
    check "Restore" in folder.start().clicker.texts[^1] # the first menu, without being asked
    check folder.offers
    check readFile(folder.saveOf(slot)) == before
    check folder.start(restoreGame, slot).clicker.hasMenu

  test "is there after quitting too":
    let folder = newFolderWith(newDealing(3))
    let quitting = folder.start(restoreGame, ord(optionsItem), ord(saveItem), yesTarget)
    check not quitting.wasClosed
    check folder.offers

  test "is not offered when it is damaged, or when the slot has another game by now":
    let folder = newFolderWith(newDealing(3))
    let path = folder / "autosave"
    discard folder.start(restoreGame)
    let kept = readFile(path)
    check folder.offers
    writeFile(path, kept[0 ..< kept.len div 2])
    check not folder.offers
    writeFile(path, kept)
    folder.putGame(newDealing(5), slot, inventedFolder)
    check not folder.offers

  test "is not offered when its file cannot be read":
    let folder = newFolderWith(newDealing(3))
    let path = folder / "autosave"
    discard folder.start(restoreGame)
    check folder.offers
    setFilePermissions(path, {})
    check not folder.offers
