## The main menu of a world, and the menus of competitions and options, against the original's.

import std/[options, os, times]
import app/keyboard
import differences, known_runs, menu_days, pairs, player, states, suites, world_days
import host/[clock, computer, input, live_clubs, live_game, processor]
from host/new_players_bridge import fillUpAt
import play/doors
import play/menus/[competition_menus, main_menu, menus, options_menu]
import original_saves/[addresses, original_memory]
import sim/teams/team_names
import ui/[competition_menus as topics, main_menu as front_menu]
import world/[game_store, guests]
import world/worlds except Player
from walks import appoint, arsenal, brentford, chelsea

const
  laterMonth = seasonFolder / "1997-10" ## without a manager
  summer = "1998-07"
  months = ["1997-08", "1998-01", "1998-06", summer] ## the last two without football
  daysOfMonth = [1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 30, 31] ## that end in other letters, or could
  playedAt = 0xA448FB'u32.listed ## for each country, one byte
  offeredClubAt = 0xA3AF76'u32.listed
  someClub = 592'i16
  countryCount = 9
  competitionsNumberedAt = 0xA44904'u32.listed ## the number of each known one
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
    memory.write(competitionsNumberedAt + uint32(i), uint8(i mod count))

proc visitAwards(pages: Pair) =
  pages.visit(ord(monthlyAwards) .. ord(annualAwards), "awards")

proc noteLeaving(menus: MenuDays): ref bool =
  ## Note that the world ends the program.
  let hasLeft = new bool
  menus.parts.doors.leave = proc () = hasLeft[] = true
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
