## Saved games of the port's own, and going on from one or from the last quiet moment.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils, times]
import helpers/[differences, invented_worlds, own_games, suites]
import app/exchange
import io/[bytes, sealed_files, stored_values]
import play/menus/game_shelf
import sim/[calendar, football_year, lists, random]
import sim/managers/manager_tables
import sim/transfers/deals
import ui/[bids, letters, menus, page_parts]
import world/[creation, game_store, soundness, worlds]
from helpers/folders import newFolder

# --- Saved games ---
# The port's own saved games: nothing gets lost, later versions can open them, and a file that
# is no whole saved game is refused in plain words.

type
  Foot = enum left, right
  LaterFoot = enum both, right, left
  Boot = object
    size: int
    foot: Foot
    owner: Option[string]
    colors: seq[string]
    price: float
  LaterBoot = object
    price: float
    studs: int
    foot: LaterFoot
    size: int
    marks: array[LaterFoot, int]
  SizedInWords = object
    size: string
  Kit = object
    boots: array[Foot, Boot]
    numbers: array[2 .. 4, int]
    feet: set[Foot]

const boot = Boot(size: -43, foot: right, owner: some("Bergkamp"), colors: @["red", "", "white"],
                  price: 59.95)

func reread[T](value: auto; start: T): T =
  result = start
  readStored(toStored(value), result)

proc refusal(data: string): string =
  ## What a player hears about a file.
  try: discard readSavedGame(data)
  except SavedGameError as error: return error.msg
  ""

proc newGame(): World =
  newInventedWorld(luck = Random(state: 7))

func findOtherNumbers(one, other: NameBook): seq[SharedName] =
  ## The names that are in another place, or not to be found at all.
  result = @[]
  for name in one.names:
    if one.numberOf(name.text, name.holder, name.owner) !=
        other.numberOf(name.text, name.holder, name.owner):
      result.add name

suite "values in a file":
  test "come back as they were":
    let kit = Kit(boots: [boot, Boot(size: high(int) div 4)], numbers: [7, -1, 300], feet: {right})
    check reread(kit, Kit()) == kit
    for size in [high(int) div 2, high(int) div 2 - 1, -(high(int) div 2) - 1, 127 shl 55]:
      check reread(Boot(size: size), Boot()).size == size
  test "are found by their names":
    let later = reread(boot, LaterBoot(studs: 6))
    check later == LaterBoot(price: 59.95, studs: 6, foot: LaterFoot.right, size: -43)
  test "have to be of the right kind":
    expect StoredError: discard reread(boot, SizedInWords())
  test "take less room if they repeat themselves":
    let song = "one-nil to the Arsenal, ".repeat(1000)
    check pack(song).len < song.len div 100
    for text in ["", "a", song, song & "x", "\0".repeat(50)]: check unpack(pack(text)) == text
    expect StoredError: discard unpack(pack(song)[0 .. ^9])

suite "a saved game of the port":
  let world = newGame()
  world.desks.add Desk(applications: @[ClubId(4)])
  let saved = world.toSavedGame("My game")

  test "is the same game again":
    check findDifference(world, readSavedGame(saved)) == ""
  test "finds everybody's names":
    check findOtherNumbers(world.names, readSavedGame(saved).names).len == 0
  test "says what it is":
    let title = readTitle(saved)
    check title.name == "My game"
    check title.date == world.game.today
    check title.leagues == {england}
  test "is written in one go":
    let path = getTempDir() / "cm-saved-game-" & $getCurrentProcessId()
    defer: removeFile(path)
    writeFile(path, "an older game")
    world.save("My game", path)
    check findDifference(world, restore(path)) == ""
    check not fileExists(path & ".new")
  test "is refused if it is damaged":
    for place in [saved.high, saved.len div 2, 60]:
      var damaged = saved
      damaged[place] = char(ord(damaged[place]) xor 1)
      check damaged.refusal == "This saved game is damaged."
    for length in [saved.len div 3, 39]:
      check saved[0 ..< length].refusal == "This saved game is damaged."
  test "is refused if it is none":
    for data in ["", "Championship", "\0".repeat(5000)]:
      check data.refusal == "This is not a saved game."
  test "is refused if it is from a later version":
    let versionAt = saved.find('\n') + 1
    var later = saved
    later[versionAt] = '\3'
    check later.refusal == "This game was saved by a later version of the program."

# --- The autosave ---
# A game that ends without being saved can go on from its last quiet moment, if the player chooses
# so. There is no original behind these games.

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
    check folder.start(restoreGame, slot, yesTarget).clicker.hasMenu

  test "gives way to another game only if the player wants that":
    const question = "<Autosave of From the original> will be lost forever. Proceed ?"
    func countQuestions(played: Played): int = played.clicker.findPages(question).len
    let newGame = @newGameClicks[0 .. 2]
    let folder = newFolderWith(newDealing(3))
    discard folder.start(restoreGame, ord(goOnItem))
    check folder.start(restoreGame, slot, noTarget).countQuestions == 1
    check folder.start(newGame & @[slot + 1, noTarget]).countQuestions == 1
    check folder.start(newGame & @[slot, yesTarget]).countQuestions == 0 # That game goes anyway.
    check folder.offers

  test "gives way without a question if the player has saved the game":
    let folder = newFolderWith(newDealing(3))
    discard folder.start(restoreGame, ord(squadsItem)) # Only looking changes nothing.
    for clicks in [@saveAndQuit, @[ord(optionsItem), ord(saveItem), noTarget, doneTarget]]:
      discard folder.start(@[restoreGame, slot] & clicks)
      check folder.start(restoreGame, slot).clicker.hasMenu

  test "gives way without a question if it is from before the player's own save":
    let folder = newFolderWith(newDealing(3))
    let (store, autosave) = (newGameStore(folder), newAutosave(folder / "autosave"))
    store.open
    store.slot = some(SlotNumber(slot))
    let world = store.restore(slot)
    autosave.copy(world, store, menuOpens)
    world.game.clubs[ClubId(0)].cash += 1
    store.save(world)
    autosave.write(store)
    check folder.offers
    check folder.start(restoreGame, slot).clicker.hasMenu

  test "is there after quitting too":
    let folder = newFolderWith(newDealing(3))
    let quitting = folder.start(@[restoreGame] & @saveAndQuit)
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

  when not defined(windows): # where nobody can forbid reading a file as easily
    test "is not offered when its file cannot be read":
      let folder = newFolderWith(newDealing(3))
      let path = folder / "autosave"
      discard folder.start(restoreGame)
      check folder.offers
      setFilePermissions(path, {})
      check not folder.offers

  test "does not hide what went wrong before, if it cannot be written then":
    let folder = newFolderWith(newDealing(3))
    var said = ""
    try:
      discard folder.playWith(newAutosave(folder / "missing" / "autosave"), Random(state: 1),
        proc (clicker: Clicker; world: World) =
          clicker.numbers = [restoreGame].toDeque
          clicker.decide = proc (clicker: Clicker) = raise newException(ValueError, "broken"),
        gameFolder = inventedFolder)
    except ValueError as problem: said = problem.msg
    check said.startsWith("broken\n\nThe game could not be kept for the next time")

# --- Quitting ---
# Going back to the first menu, and from there on with any game.

func isFirstMenu(texts: seq[string]): bool =
  "Restore" in texts and "Delete" in texts

proc checkWayBack(way, leaving: openArray[int]; place: int) =
  ## Do something from the main menu, quit, and go on with the autosave: that leads to a page that
  ## had been seen before, at this place.
  let folder = newFolderWith(newDealing(3))
  let before = readFile(folder.saveOf(slot))
  let texts = folder.start(@[restoreGame] & @way & @leaving &
                           @[restoreGame, autosaveTarget]).clicker.texts
  check texts.countIt(it.isFirstMenu) == 2
  let seen = texts[place].deduplicate
  check texts[^1].countIt(it in seen) >= seen.len - 1 # but for who is being restored
  check readFile(folder.saveOf(slot)) == before

suite "quitting a game":
  test "leads to the first menu, from where the autosave goes on at the same place":
    const (mainMenu, news) = (1, 2) # after the first menu
    checkWayBack([ord(squadsItem), 0], [star], mainMenu)
    checkWayBack([], [ord(optionsItem), ord(quitItem), yesTarget], mainMenu)
    checkWayBack([ord(goOnItem)], [star], news)

  test "is only done when the player is sure, and leaves the program from the first menu":
    let folder = newFolderWith(newDealing(3))
    let stayed = folder.start(restoreGame, ord(optionsItem), ord(quitItem), noTarget)
    check stayed.wasClosed and stayed.clicker.texts.countIt(it.isFirstMenu) == 1
    let left = folder.start(restoreGame, star, startTargets[bestManagersItem], star, star)
    check not left.wasClosed and left.clicker.texts.countIt(it.isFirstMenu) == 3

  test "leaves nothing behind for a new game":
    let folder = newFolderWith(newDealing(3))
    let instead = @newGameClicks[0 .. 3] & @[yesTarget] & @newGameClicks[4 .. ^1] # in its slot
    let clicks = @[restoreGame, ord(goOnItem), star] & instead & @saveAndQuit
    discard folder.playUntilClosed(newAutosave(folder / "autosave"), newGameNames, clicks,
                                   leaves = false, skipsNews = true, gameFolder = inventedFolder)
    let world = restore(folder.saveOf(slot))
    check world.findFault == ""
    check world.game.humans.len == 1 and world.deals.len == 0
    check world.game.seasonsBegun == 1

# --- Questions about saving ---
# What the port alone asks about saving the game, and how it goes on in the next season.

type
  Evening = object
    ## What was seen after going on from the main menu.
    pages: seq[string]
    isSaved: bool ## Is another game in the slot than before?

const
  fourWeeks = 28
  goOnOrNo = noTarget ## as in the main menu, which has the same number for going on
  lastDay = Date(year: 1998, month: 7, day: 15)
  lastMonth = Date(year: 1998, month: 7, day: 1)

func daysBefore(date: Date; count: int): Date =
  result = date
  for _ in 1 .. count: result = result.dayBefore

proc newMorning(today: Date): World =
  ## A game with several persons, on another day.
  result = newSharedWorld()
  result.game.today = some(today)
  result.game.weekday = today.weekday
  result.lastSave = none(Date) # saving it writes one

func joined(clicker: Clicker): seq[string] =
  ## What each page said. The words of a letter are drawn one by one, and twice.
  clicker.texts.mapIt(it.deduplicate(isSorted = true).join(" "))

func count(pages: seq[string]; text: string): int = pages.countIt(text in it)

proc goOn(world: World; lastSave: Date; clicks: varargs[int]): Evening =
  ## Restore the game, and click all this. The four weeks begin anew whenever the program starts, so
  ## the last time is only set then.
  let (folder, clicks) = (newFolder(), clicks.toDeque)
  folder.putGame(world, slot, inventedFolder)
  let played = folder.playWith(newAutosave(folder / "autosave"), Random(state: 1),
    proc (clicker: Clicker; world: World) =
      clicker.numbers = [startTargets[restoreItem]].toDeque
      clicker.decide = proc (clicker: Clicker) =
        world.lastSave = some(lastSave)
        clicker.decide = nil
        (clicker.numbers, clicker.leaves) = (clicks, true)
        clicker.click(clicker.numbers.popFirst),
    gameFolder = inventedFolder)
  doAssert played.wasClosed and played.clicker.numbers.len == 0, "the program ended too soon"
  Evening(pages: played.clicker.joined,
          isSaved: newGameStore(folder).restore(slot).lastSave.isSome)

suite "saving a game of the port alone":
  test "is offered after four weeks without it":
    let today = newSharedWorld().game.today.get
    const question = "It is now four weeks since you last saved"
    for (answer, isSaved) in {yesTarget: true, noTarget: false}:
      let evening = newMorning(today).goOn(today.daysBefore(fourWeeks), ord(goOnItem), answer)
      check evening.pages.count(question) == 1
      check evening.isSaved == isSaved
    let later = newMorning(today).goOn(today.daysBefore(fourWeeks + 1), ord(goOnItem))
    check later.pages.count(question) == 0 # it is asked once

  test "is offered before the statistics of the season":
    for (answer, isSaved) in {yesTarget: true, noTarget: false}:
      let evening = newMorning(lastDay).goOn(lastDay.dayBefore, ord(goOnItem), answer)
      check evening.pages.count("going to update some in-game stats") == 1
      check evening.isSaved == isSaved

  test "is told after them":
    let world = newMorning(lastDay.dayAfter)
    world.plan.endsYear = true
    let evening = world.goOn(lastDay, doneTarget)
    check evening.pages.count("The in-game stats have now been updated") == 1
    check evening.isSaved

proc goOnFrom(world: World; folder: string): Played =
  ## Leave every page until another season begins.
  folder.putGame(world, slot, inventedFolder)
  folder.playWith(newAutosave(folder / "autosave"), Random(state: 1),
    proc (clicker: Clicker; world: World) =
      clicker.numbers = [startTargets[restoreItem]].toDeque
      clicker.decide = proc (clicker: Clicker) =
        let canLeave = clicker.exchange.readControls.anyIt(it.number == doneTarget)
        if world.game.today.get.isYearStart: clicker.leave
        else: clicker.click(if canLeave: doneTarget else: goOnOrNo),
    gameFolder = inventedFolder)

suite "the end of a season of the port alone":
  test "leads to the next season in 2026 too":
    let played = newMorning(Date(year: 2026, month: 7, day: 15)).goOnFrom(newFolder())
    check played.wasClosed
    check played.world.game.season == 2026

  test "leads to the next season before that":
    let played = newWorldOn(lastMonth).goOnFrom(newFolder())
    check played.wasClosed
    check played.world.game.season == 1998

# --- The shelf ---
# Saved and new games without the original.

const leagues = {england}

type Setting = object
  world: World
  store: GameStore
  shelf: GameShelf

proc newSetting(folder = newFolder()): Setting =
  result = Setting(world: World(random: Random(state: 11)),
                   store: newGameStore(folder, inventedFolder))
  result.shelf = result.world.newShelf(result.store, newAutosave(""))
  result.shelf.beginStart
  result.store.open

proc beginGame(setting: Setting; slot: SlotNumber; name: string) =
  ## As the pages do it.
  let shelf = setting.shelf
  shelf.useDatabase(inventedFolder)
  shelf.keepLeagues(leagues)
  shelf.store.slot = some(slot)
  shelf.store.name(slot, name)
  shelf.beginNew
  for step in LoadingStep: shelf.load(step)
  shelf.endStart

func listUsed(slots: Slots): seq[int] =
  result = @[]
  for number, slot in slots:
    if slot.isUsed: result.add number

suite "the shelf of the port":
  test "keeps a game and what it is called":
    let folder = newFolder()
    let one = newSetting(folder)
    one.beginGame(3, "Up the Gunners")
    check one.shelf.readSlots.listUsed.len == 0
    one.store.save(one.world)
    let other = newSetting(folder)
    check other.shelf.readSlots.listUsed == @[3]
    check other.shelf.readSlots[3].name == "Up the Gunners"
    check other.shelf.readSlots[3].date == one.world.game.today
    other.shelf.restore(3)
    check findDifference(one.world, other.world) == ""
    other.store.delete(3)
    check other.shelf.readSlots[3] == Slot(name: "Unused Game #3")
    check newSetting(folder).shelf.readSlots.listUsed.len == 0
  test "makes the game that the leagues and the luck give":
    let setting = newSetting()
    setting.beginGame(1, "A game")
    let world = newInventedWorld(leagues, luck = Random(state: 11))
    check findDifference(setting.world, world) == ""
    check not setting.world.game.isBeingSetUp
  test "shows a damaged game, and says why it cannot be opened":
    let folder = newFolder()
    writeFile(folder / "game-2.save", "nonsense")
    let shelf = newSetting(folder).shelf
    check shelf.readSlots[2] == Slot(name: "Damaged Game #2", isUsed: true)
    expect SavedGameError: shelf.restore(2)
  test "shows a game that nobody may read, and says why it cannot be opened":
    let folder = newFolder()
    let path = folder / "game-2.save"
    writeFile(path, "a game")
    setFilePermissions(path, {})
    defer: setFilePermissions(path, {fpUserRead, fpUserWrite})
    let shelf = newSetting(folder).shelf
    check shelf.readSlots[2] == Slot(name: "Damaged Game #2", isUsed: true)
    expect SavedGameError: shelf.restore(2)
  test "keeps the best managers of all games":
    let folder = newFolder()
    let store = newSetting(folder).store
    check store.bestManagers[0].name != ""
    store.bestManagers[0] = BestManager(name: "Somebody New", club: "Leyton Orient", points: 9999)
    store.saveHall
    check newSetting(folder).store.bestManagers == store.bestManagers
    writeFile(folder / "hall-of-fame", "nonsense")
    check newSetting(folder).store.bestManagers == newSetting().store.bestManagers
