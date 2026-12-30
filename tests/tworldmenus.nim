## From the start of the program to a game, and all its menus, in a world and in the original.

import std/[options, os, times]
import helpers/[creations, differences, display_twins, known_runs, lone_days, menu_days, new_worlds,
                original_alone, pairs, player, states, suites, watched_days, world_days]
import host/[addresses, computer, devices, live_game, page_display, processor, slots]
import app/[player_input, shown_game]
import io/[stored_values, translations]
import original_saves/original_memory
import play/[doors, shown_world]
import play/matches/match_host
import play/menus/[game_shelf, main_menu, menus, start]
import sim/lists
import sim/teams/team_kinds
import ui/[display, languages, letters, menus]
import world/[game_store, guests]
import sim/games except Player
import ui/competition_menus as topics
import ui/menus as front_menu
import world/worlds except Player
from host/player_bridges import fillUpAt
from helpers/walks import appoint, arsenal, brentford, chelsea

# --- Menus ---
# The main menu of a world, and the menus of competitions and options, against the original's.

const
  laterMonth = seasonFolder / "1997-10" ## without a manager
  summer = "1998-07"
  months = ["1997-08", "1998-01", "1998-06", summer] ## the last two without football
  daysOfMonth = [1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 30, 31] ## that end in other letters, or could
  offeredClubAt = 0xA3AF76'u32.listed
  someClub = 592'i16
  countryCount = 9
  knownCompetitions = 0x55
  allButtons = 0 .. 11 ## that a menu can have
  minorItem = 6 ## of the English menu
  creditsPages = 9
  no = 0
  longStep = initDuration(milliseconds = 250) ## of the clock, so that patience ends soon

proc typeKey(pages: Pair; key: uint16; where: string) =
  discard pages.act(where, proc (player: Player) =
    player.computer.input.pressKey(key)
    player.wait)

proc offerClub(memory: OriginalMemory) = memory.write(offeredClubAt, someClub)
  ## What a page may have left when the player went back from it with the Escape key.

proc goOn(pages: Pair) = pages.pressLast(ord(goOnItem), "going on")

proc offerOnly(memory: OriginalMemory; country: int) =
  ## Play only the leagues of one country, and give the known competitions different numbers, as far
  ## as there are enough.
  let count = memory.countCompetitions
  for other in 0 ..< countryCount:
    memory.write(playedAt + uint32(other), uint8(other == country))
  for i in 0 ..< knownCompetitions:
    memory.write(competitionNumbersAt + uint32(i), uint8(i mod count))

proc visitAwards(pages: Pair) =
  pages.visit(ord(monthlyAwards) .. ord(annualAwards), "awards")

proc noteLeaving(menus: MenuDays): ref bool =
  ## Note that the player quits the game.
  let hasLeft = new bool
  menus.parts.doors.quitGame = proc () = hasLeft[] = true
  hasLeft

proc fillUp(days: WorldDays; team: ClubId) =
  ## Let both make players up for a team.
  days.doStep("a team that is filled up",
              hosted = proc () = discard days.hosted.call(fillUpAt, {eax: int(team), edx: 0}),
              own = proc () = days.world.fillUpTeam(team))

suite "the main menu of a world":
  comparedTest "leads to every page, and forgets a club that was offered":
    let menus = newMenuDays(State.mainMenu.makePath, offerClub)
    check menus.world.game.offeredClub.isSome
    menus.walk("the main menu", mainMenuAt, showMainMenu, proc (pages: Pair) =
      pages.typeKey(enterKey.toBios, "the main menu after Enter")
      pages.visit(allButtons, "the main menu", skipped = @[ord(goOnItem)])
      pages.goOn)
    check menus.world.game.offeredClub.isNone
    check menus.world.game.lastTurn == menus.world.game.today
    menus.close

  comparedTest "goes with the day and with the time of the year":
    let menus = newMenuDays(laterMonth, waitForPlayer)
    for day in daysOfMonth:
      menus.days.goTo(day)
      menus.walk("day " & $day, mainMenuAt, showMainMenu, goOn)
    menus.close
    for month in months:
      let menus = newMenuDays(seasonFolder / month, waitForPlayer)
      menus.walk(month, mainMenuAt, showMainMenu, proc (pages: Pair) =
        if month == summer:
          pages.visit(allButtons, month, skipped = @[ord(goOnItem), ord(optionsItem)])
        pages.goOn)
      menus.close

  comparedTest "goes on without a manager, and saves the game":
    let menus = newMenuDays(laterMonth)
    for computer in [menus.days.hosted, menus.days.screen]: computer.clock.setStep(longStep)
    menus.walk("nobody is there", mainMenuAt, showMainMenu, proc (pages: Pair) =
      doAssert false, "the menu waits")
    check menus.world.lastSave == menus.world.game.today
    check menus.days.display.lastText == "" # as nobody is there to be told
    menus.close

  comparedTest "has nothing from the board of somebody on holiday":
    const away = HumanId(1)
    let menus = newMenuDays(severalManagers.makePath, proc (memory: OriginalMemory) =
      var human = memory.readGame.humans[away]
      human.isOnHoliday = true
      memory.writeHuman(away, human))
    var silentCount = 0
    menus.walk("the main menu", mainMenuAt, showMainMenu, proc (pages: Pair) =
      for number in 0 .. 2:
        pages.press(ord(boardItem), "whose board")
        pages.press(number, "the board of team " & $number)
        if pages.port.controlNumbers == mainMenuControls: inc silentCount
        else: pages.press(doneControl, "the board of team " & $number & ", done")
      pages.goOn)
    check silentCount == 1
    menus.close

  comparedTest "sends players away who were made up for a team":
    let menus = newMenuDays(State.mainMenu.makePath)
    let england = menus.world.game.findTeam("England").get
    menus.days.fillUp(england)
    check menus.world.filledTeams == @[england]
    menus.walk("the main menu", mainMenuAt, showMainMenu, goOn)
    check menus.world.filledTeams.len == 0
    menus.close

  comparedTest "tells what the boards think in the middle of a season":
    let teams = [arsenal, chelsea, brentford]
    let menus = newMenuDays(seasonFolder / "1998-06", proc (memory: OriginalMemory) =
      for number, team in teams: memory.appoint(team, number))
    menus.walk("the main menu", mainMenuAt, showMainMenu, proc (pages: Pair) =
      for number in 0 ..< teams.len:
        pages.press(ord(boardItem), "whose board")
        pages.press(number, "the board of team " & $number)
        pages.press(doneControl, "the board of team " & $number & ", done")
      pages.goOn)
    menus.close

  comparedTest "comes back at once with the Escape key":
    let menus = newMenuDays(State.mainMenu.makePath)
    menus.walk("the main menu", mainMenuAt, showMainMenu, proc (pages: Pair) =
      for path in [@[], @[1], @[1, 2, 0], @[2, 0], @[3, 0], @[4, 2], @[6, 1]]:
        for number in path: pages.press(number, "to a page of " & $path)
        pages.typeKey(escapeKey.toBios, "Escape after " & $path)
        check pages.port.controlNumbers == mainMenuControls
      pages.goOn)
    menus.close

suite "the menus of competitions of a world":
  comparedTest "lead to every competition":
    let menus = newMenuDays(laterMonth, waitForPlayer)
    menus.walk("competitions", competitionsAt, showCompetitions, proc (pages: Pair) =
      pages.visitAwards
      for topic in internationalTopic .. englishTopic:
        pages.press(ord(topic), $topic)
        pages.visit(allButtons, $topic, skipped = if topic == englishTopic: @[minorItem] else: @[])
        if topic == englishTopic:
          pages.press(minorItem, "minor competitions")
          pages.visit(allButtons, "minor competitions")
          pages.press(doneControl, "minor competitions, done")
        pages.press(doneControl, $topic & ", done")
      pages.pressLast(doneControl, "leaving"))
    menus.close

  comparedTest "lead to awards that nobody has won yet":
    let menus = newMenuDays(State.mainMenu.makePath, waitForPlayer)
    menus.walk("competitions", competitionsAt, showCompetitions, proc (pages: Pair) =
      pages.visitAwards
      pages.pressLast(doneControl, "leaving"))
    menus.close

  comparedTest "are there for every country":
    let menus = newMenuDays(State.mainMenu.makePath)
    let opened = menus.noteCompetitions
    for country in 0 ..< countryCount:
      menus.days.vary(proc (memory: OriginalMemory) = memory.offerOnly(country))
      menus.walk("country " & $country, competitionsAt, showCompetitions, proc (pages: Pair) =
        for topic in englishTopic .. portugueseTopic:
          if not pages.port.has(ord(topic)): continue
          pages.press(ord(topic), $topic)
          for number in allButtons:
            if pages.port.has(number) and (topic, number) != (englishTopic, minorItem):
              pages.press(number, $topic & ", button " & $number)
          pages.press(doneControl, $topic & ", done")
        pages.pressLast(doneControl, "leaving"))
    check opened.own[].len > 30
    for id in opened.own[]: note(int(id))
    if not isAlone(): check opened.hosted[] == opened.own[]
    menus.close

suite "the menu of options of a world":
  comparedTest "shows the credits and the fan club":
    let menus = newMenuDays(State.mainMenu.makePath)
    menus.walk("options", optionsAt, showOptions, proc (pages: Pair) =
      pages.press(ord(creditsItem), "credits")
      for page in 2 .. creditsPages: pages.press(2, "credits, page " & $page)
      for page in 2 .. creditsPages: pages.press(1, "credits, back from " & $page)
      pages.press(doneControl, "credits, done")
      pages.press(ord(fanClubItem), "fan club")
      pages.press(doneControl, "fan club, done")
      pages.pressLast(doneControl, "leaving"))
    menus.close

  comparedTest "saves the game, and asks whether to quit":
    let menus = newMenuDays(State.mainMenu.makePath)
    let hasLeft = menus.noteLeaving
    menus.walk("options", optionsAt, showOptions, proc (pages: Pair) =
      pages.press(ord(saveItem), "saving")
      pages.press(no, "not quitting")
      pages.pressLast(doneControl, "leaving"))
    let store = menus.parts.menus.store
    check menus.world.lastSave == menus.world.game.today
    check findDifference(store.restore(store.slot.get), menus.world) == ""
    check not hasLeft[]
    menus.close

# --- The start ---
# The way from the start of the program to a game, in a world and in the original. The port chooses
# a folder on pages of its own, which `tpages.nim` tests.

const
  (logosBegin, logosEnd) = (0x44D2A'u32, 0x44D98'u32)
  originalsFolder = "C:\\" ## as the original calls it
  oldName = "msgid \"Import Game Data\"\nmsgstr \"Change Directory\"\n"
    ## This button of the port does more than the original's.
  slotFiles = ["gndata", "pldata"] ## two of those that a saved game has
  slot = 5
  neighbours = [[0, 5, 1], [1, 3, 4], [4, 2, 6], [6, 8, 7]] ## in the title of a game

type Start = object
  days: WorldDays
  menus: Menus
  shelf: GameShelf
  saved: array[2, ref bool] ## whether the game is one that was saved, as each of them says

template inOriginalsFolder(action: untyped) =
  ## Let the files of the game be in a folder that has the name which the original shows.
  let (before, folder) = (getCurrentDir(), newFolder())
  createSymlink(gameFolder, folder / originalsFolder)
  setCurrentDir(folder)
  try: action
  finally: setCurrentDir(before)

proc newStart(luck = 7'u32): Start =
  ## Both before the first page. What the original prints on the console nobody sees, and the port
  ## has no logos.
  let random = Random(state: luck)
  let days = newWorldDays(starting.makePath, proc (memory: OriginalMemory) =
    memory.writeRandom(random), created = World(random: random))
  if not isAlone():
    days.hosted.onReaching(printAt, proc (computer: Computer) = computer.returnFromRoutine)
    days.hosted.onReaching(logosBegin, proc (computer: Computer) =
      computer.processor[eip] = logosEnd.listed)
    days.hosted.mendSlips
  let menus = days.world.newMenus(newGameStore(newFolder(), originalsFolder), days.display,
                                  days.newPhotoDoors, {wrongPlaceEndings})
  let shelf = days.world.newShelf(menus.store, newAutosave(""), kept = {Bug.low .. Bug.high})
  shelf.additions = {}
  shelf.showsDates = false
  days.display.game = days.world.newShownWorld(newDoors())
  speak(oldName.readTranslations)
  Start(days: days, menus: menus, shelf: shelf, saved: [new bool, new bool])

proc walk(start: Start; go: proc (pages: Pair)) =
  ## Go from the first menu to a game.
  let rules = NewGameRules(warnsOfSpace: true, runsTitleTogether: true)
  inOriginalsFolder:
    start.days.walkStep("the start",
      hosted = proc () =
        start.saved[0][] = (start.days.hosted.call(startGameAt, {eax: 0}) and 0xFF) != 0,
      own = proc () = start.saved[1][] = start.menus.showStart(start.shelf, rules),
      walk = proc (pages: Pair) =
        pages.setForgotten
        go(pages))

proc press(pages: Pair; item: StartItem; where: string) = pages.press(startTargets[item], where)

proc finish(pages: Pair; number: int) =
  if pages.press(number, "the end").isNone: raise newException(Mismatch, "there is no game yet")

proc fill(start: Start; slots: openArray[int]) =
  ## Have something in these slots.
  let world = restore(State.mainMenu).readWorld
  for slot in slots:
    start.menus.store.keepOther(slot, "Unused Game #" & $slot, world)
    if isAlone(): continue
    for file in slotFiles:
      start.days.hosted.disk.replaceWritten(file & $slot & ".s16", "a game")

proc saveGame(start: Start) =
  ## Have a whole game in one slot.
  let saved = restore(State.mainMenu)
  saved.computer.saveSlot(1) # so that the files are as new as the memory
  if not isAlone(): start.days.hosted.putGame(saved.computer, slot)
  let world = saved.readWorld
  world.game.offeredClub = none(ClubId) # which the files do not have
  start.menus.store.keepOther(slot, "Unused Game #" & $slot, world)

func forgetUnsaved(hosted, own: World) =
  ## The original does not keep its random numbers in a saved game. In the port nobody has offered
  ## the player a team then.
  hosted.random = own.random
  hosted.game.offeredClub = none(ClubId)

proc compare(start: Start; isSaved: bool) =
  ## Are both games the same, and do both say whether it was saved?
  let own = start.days.world
  own.putInOrder
  note(toStored(own[]))
  for each in start.saved[ord(isAlone()) .. 1]:
    if each[] != isSaved: raise newException(Mismatch, "one of them says that it was saved, or not")
  if isAlone(): return
  let memory = start.days.hosted.memory
  if isSaved: memory.exchangeClubNames
  else:
    memory.forgetUnread(own)
    own.takeNameOrder(memory)
  let hosted = start.days.hosted.readWorld
  hosted.plan = own.plan # What comes next is only decided after this.
  if isSaved: hosted.forgetUnsaved(own)
  hosted.putInOrder
  let difference = findDifference(hosted, own)
  if difference != "": raise newException(Mismatch, "the game" & difference)

proc leaveLeagues(pages: Pair) =
  ## Choose none, and read what is said about it. The original also says that three are the most.
  for player in pages.players: player.press(doneControl)
  pages.press(doneControl, "leaving the leagues")

suite "the start of the program in a world":
  teardown: speak(Translations())

  comparedTest "leads to a new game":
    let start = newStart()
    start.walk(proc (pages: Pair) =
      pages.press(newGameItem, "leagues")
      for number in [0, 2, 0, 1, 8]: pages.press(number, "league " & $number)
      pages.press(doneControl, "slots")
      pages.press(3, "name")
      pages.enter("!", "teams")
      pages.press(3, "a team")
      pages.press(yesTarget, "first name")
      pages.enter("Fennel", "second name")
      pages.enter("Porter", "more teams")
      pages.finish(doneControl))
    start.compare(isSaved = false)
    check start.menus.store.nameOf(3) == "Saved Game #3!"
    start.days.close

  comparedTest "leads everywhere and back without a saved game":
    let start = newStart()
    start.walk(proc (pages: Pair) =
      pages.press(bestManagersItem, "hall of fame")
      pages.press(doneControl, "hall of fame, done")
      for item in [restoreItem, deleteItem]:
        pages.press(item, "no saved games")
        pages.press(doneControl, "no saved games, done")
      for leagues in neighbours:
        pages.press(newGameItem, "leagues")
        for number in leagues: pages.press(number, "league " & $number)
        pages.press(doneControl, "slots for " & $leagues)
        pages.press(doneControl, "slots, cancel")
      pages.press(newGameItem, "leagues")
      for number in [4, 6, 7, doneControl]: pages.press(number, "slots")
      pages.press(1, "name")
      pages.escape("no name")
      pages.leaveLeagues)
    start.days.close

  comparedTest "loads and deletes saved games":
    let start = newStart()
    start.fill([2])
    start.saveGame
    start.walk(proc (pages: Pair) =
      pages.press(newGameItem, "leagues")
      for number in [1, doneControl, slot]: pages.press(number, "a slot in use")
      pages.press(noTarget, "keeping the old game")
      pages.press(doneControl, "the wrong message")
      pages.leaveLeagues
      pages.press(deleteItem, "which to delete")
      pages.press(doneControl, "none")
      for number in [startTargets[deleteItem], 2, noTarget]: pages.press(number, "not deleting")
      for number in [startTargets[deleteItem], 2, yesTarget]: pages.press(number, "deleting")
      for number in [startTargets[deleteItem], noTarget]: pages.press(number, "a single one")
      pages.finish(startTargets[restoreItem]))
    start.compare(isSaved = true)
    start.days.close

# --- Messages ---
# Who sends a message that a world shows, and whether anybody has to read it, against the original.

proc findDifferentLetter(state: State): string =
  ## Let every team and every competition send a message.
  let player = restore(state, originalOnly)
  defer: player.close
  let world = player.computer.readWorld
  let shown = world.newShownWorld(newDoors())
  proc compare(message: Message): string =
    let (own, original) = (shown.address(message, yesOrNo),
                           player.computer.memory.address(message, yesOrNo))
    if own != original: $own & " is not " & $original else: ""
  for number in 0 ..< world.game.clubs.len:
    if result == "": result = compare(Message(team: ClubId(number), title: "Title", text: "Text"))
  for number in 0 ..< world.game.competitions.len:
    if result == "":
      result = compare(Message(competition: some(CompetitionId(number)), text: "Text"))
  if result == "": result = compare(Message(heading: "A heading", text: "Text"))

proc isUnattended(state: State; isInMenu = false): bool =
  ## Whether the game goes on by itself, which has to be the same in both.
  let player = restore(state, originalOnly)
  defer: player.close
  let own = player.computer.readWorld.newShownWorld(newDoors())
  own.isInMenu = isInMenu
  if isInMenu: player.computer.memory.write(isMenuOpenAt, 1'u8)
  let original = ShownOriginal(computer: player.computer)
  doAssert own.today == original.today
  var expected: bool
  let answer = addr expected
  player.perform(proc () = answer[] = original.isUnattended)
  result = own.isUnattended
  doAssert result == expected, $state

suite "messages of a world on the display":
  test "lets the same teams and competitions send messages":
    check findDifferentLetter(severalManagers) == ""
  test "knows whether the game goes on by itself":
    check not isUnattended(severalManagers)
    check isUnattended(unattended)
    check not isUnattended(unattended, isInMenu = true)
    check not isUnattended(State.mainMenu)
