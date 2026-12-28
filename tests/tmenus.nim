## The port's front menus against the original's.

import std/[options, os, times]
import app/keyboard
import original_saves/[addresses, club_reader, game_reader, original_memory]
import host/[clock, computer, input, live_game, menus_bridge, processor]
import comparison, pairs, player, states, suites

const
  laterMonth = seasonFolder / "1997-10"
  summer = "1998-07"
  months = ["1997-08", "1998-01", "1998-06", summer] ## the last two without football
  days = [1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 30, 31] ## that end in different letters, or could
  isMenuOpenAt = 0xA44966'u32.listed
  settingUpAt = 0xA44965'u32.listed ## or pages without a manager close by themselves
  playedAt = 0xA448FB'u32.listed ## for each country, one byte
  offeredClubAt = 0xA3AF76'u32.listed
  someClub = 592'i16
  openPagesAt = [0xA4495D'u32.listed, 0xA4495E'u32.listed, 0xA44962'u32.listed,
                 0xA44963'u32.listed, 0xA44964'u32.listed]
  dayAt = 0xA4496C'u32.listed
  countryCount = 9
  competitionsNumberedAt = 0xA44904'u32.listed ## the number of each known one
  knownCompetitions = 0x55
  competitionPage = 0x2FC94'u32
  mostItems = 12 ## of a menu
  playedTopics = [0, 1, 2] ## whose competitions are in the game
  awards = [11, 12]
  minorItem = 6 ## of the English menu
  creditsPages = 9
  (yes, no) = (1, 0)
  longStep = initDuration(milliseconds = 250) ## of the clock, so that patience ends soon

  # The original's own way back to the front menu for the Escape key.
  menuScratch: seq[Part] = @[(0xA06028'u32, 44)]

proc closeMenu(memory: OriginalMemory) =
  ## The snapshots are from inside of the front menu, which now opens anew.
  memory.write(isMenuOpenAt, 0'u8)

proc leaveTraces(memory: OriginalMemory) =
  ## What a page may have left when the player went back from it with the Escape key.
  memory.closeMenu
  memory.write(offeredClubAt, someClub)
  for place in openPagesAt: memory.write(place, 2'u8)

proc waitForPlayer(memory: OriginalMemory) =
  memory.closeMenu
  memory.write(settingUpAt, 1'u8)

proc takeNames(memory: OriginalMemory) =
  ## Let whoever plays have given no name.
  const lastNameAt = 4
  memory.closeMenu
  for human in memory.readGame.humans.items:
    let record = human.manager.placeOf.address
    for place in [record, record + lastNameAt]:
      let text = memory.read(place, Address)
      memory.write(place, text + Address(memory.readText(text).len)) # where it ends

proc newMenuPair[T: State | string](snapshot: T;
                                    prepare: proc (memory: OriginalMemory) = closeMenu): Pair =
  result = newPair(snapshot, prepare)
  result.ignoresAnswers = true

proc typeKey(pair: Pair; key: uint16; where: string) =
  discard pair.act(where, proc (player: Player) =
    player.computer.input.pressKey(key)
    player.wait)

proc visitItems(pair: Pair; where: string; skipped: set[0 .. mostItems] = {}) =
  ## Each button of the menu that is open, there and back.
  for number in 0 ..< mostItems:
    if number in skipped or not pair.original.has(number): continue
    pair.press(number, where & ", button " & $number)
    pair.press(doneControl, where & ", button " & $number & ", done")

proc visitAwards(pair: Pair) =
  ## The awards of a month and those of the season, from the menu of competitions.
  for number in awards:
    pair.press(number, "awards")
    pair.press(doneControl, "awards, done")

proc offerOnly(memory: OriginalMemory; country: int) =
  ## Play only the leagues of one country, and give the known competitions different numbers, as far
  ## as there are enough.
  let count = memory.countCompetitions
  for other in 0 ..< countryCount:
    memory.write(playedAt + uint32(other), uint8(other == country))
  for i in 0 ..< knownCompetitions:
    memory.write(competitionsNumberedAt + uint32(i), uint8(i mod count))

proc noteCompetitions(player: Player): ref seq[uint32] =
  ## Note which competitions are opened, instead of showing them.
  let opened = new seq[uint32]
  player.computer.onReaching(competitionPage, proc (computer: Computer) =
    opened[].add computer.processor[eax] and 0xFFFF
    computer.returnFromRoutine)
  opened

suite "the front menus":
  test "lead to every page":
    let pair = newMenuPair(mainMenu, leaveTraces)
    pair.begin(mainMenuAt, noRegisters, "the front menu")
    pair.typeKey(uint16(enterKey), "the front menu after Enter")
    pair.visitItems("the front menu", skipped = {0})
    require pair.press(0, "going on").isSome
    pair.compareEverything(menuScratch)

  test "have a title for each kind of day":
    let pair = newMenuPair(laterMonth, waitForPlayer)
    for day in days:
      for player in [pair.original, pair.port]:
        player.computer.memory.write(dayAt, uint8(day))
      pair.begin(mainMenuAt, noRegisters, "day " & $day)
      require pair.press(0, "going on").isSome
    pair.close

  test "go with the time of the year":
    for month in months:
      let pair = newMenuPair(seasonFolder / month, waitForPlayer)
      pair.begin(mainMenuAt, noRegisters, month)
      if month == summer: pair.visitItems(month, skipped = {0, 6})
      require pair.press(0, "going on").isSome
      pair.compareEverything(menuScratch)

  test "go on without a manager":
    let pair = newMenuPair(laterMonth)
    for player in [pair.original, pair.port]: player.computer.clock.setStep(longStep)
    require pair.begin(mainMenuAt, noRegisters, "nobody is there").isSome
    pair.compareEverything(menuScratch)

  test "lead back at once with the Escape key":
    let pair = newMenuPair(mainMenu)
    pair.begin(mainMenuAt, noRegisters, "the front menu")
    for path in [@[], @[1], @[1, 2, 0], @[2, 0], @[3, 0], @[4, 2], @[6, 1]]:
      for number in path: pair.press(number, "to a page")
      pair.typeKey(uint16(escapeKey), "Escape after " & $path)
      check pair.port.controlNumbers == mainMenuControls
    require pair.press(0, "going on").isSome
    pair.compareEverything(menuScratch)

suite "the menus of competitions":
  test "lead to every competition":
    let pair = newMenuPair(laterMonth, waitForPlayer)
    pair.begin(competitionsAt, noRegisters, "competitions")
    pair.visitAwards
    for topic in playedTopics:
      pair.press(topic, "topic " & $topic)
      pair.visitItems("topic " & $topic)
      if topic == 2:
        pair.press(minorItem, "minor competitions")
        pair.visitItems("minor competitions")
        pair.press(doneControl, "minor competitions, done")
      pair.press(doneControl, "topic, done")
    require pair.press(doneControl, "leaving").isSome
    pair.compareEverything(menuScratch & awardScratch)

  test "lead to awards that nobody has won yet":
    let pair = newMenuPair(mainMenu, waitForPlayer)
    pair.begin(competitionsAt, noRegisters, "competitions")
    pair.visitAwards
    require pair.press(doneControl, "leaving").isSome
    pair.compareEverything(menuScratch & awardScratch)

  test "are there for every country":
    let pair = newMenuPair(mainMenu)
    let (expected, opened) = (pair.original.noteCompetitions, pair.port.noteCompetitions)
    for country in 0 ..< countryCount:
      for player in [pair.original, pair.port]:
        player.computer.memory.offerOnly(country)
      pair.begin(competitionsAt, noRegisters, "country " & $country)
      for topic in 2 .. 10:
        if not pair.original.has(topic): continue
        pair.press(topic, "topic " & $topic)
        for number in 0 ..< mostItems:
          if pair.original.has(number) and (topic, number) != (2, minorItem):
            pair.press(number, "topic " & $topic & ", button " & $number)
        pair.press(doneControl, "topic, done")
      require pair.press(doneControl, "leaving").isSome
    check expected[].len > 30
    check opened[] == expected[]
    pair.compareEverything(menuScratch)

suite "the menu of managers":
  test "sends one on holiday and back":
    let pair = newMenuPair(mainMenu)
    pair.begin(managersAt, noRegisters, "managers")
    for answer in [no, yes, no, yes]:
      pair.press(5, "holiday")
      pair.press(answer, "holiday, answer")
    pair.compareEverything(menuScratch)

  test "asks somebody without a name about a holiday":
    let pair = newMenuPair(mainMenu, takeNames)
    pair.begin(managersAt, noRegisters, "managers")
    for answer in [yes, no]:
      pair.press(5, "holiday")
      pair.press(answer, "holiday, answer")

  test "asks somebody without a name whether they resign or retire":
    for number in [4, 6]:
      let pair = newMenuPair(mainMenu, takeNames)
      pair.begin(managersAt, noRegisters, "managers")
      pair.press(number, "leaving")
      pair.press(no, "leaving, no")
      pair.press(number, "leaving again")
      pair.press(yes, "leaving, yes")
      pair.press(doneControl, "has left")

  test "lets one resign":
    let pair = newMenuPair(mainMenu)
    pair.begin(managersAt, noRegisters, "managers")
    pair.press(4, "resigning")
    pair.press(yes, "resigning, yes")
    pair.press(doneControl, "resigned")
    for number in [4, 5]:
      pair.press(number, "nobody has a team")
      pair.press(doneControl, "nobody has a team, done")
    pair.press(6, "retiring")
    pair.press(yes, "retiring, yes")
    pair.press(6, "nobody is left")
    pair.press(doneControl, "nobody is left, done")
    pair.compareEverything(menuScratch)

  test "retires each of several":
    for retired in 0 .. 2:
      let pair = newMenuPair(severalManagers)
      pair.begin(managersAt, noRegisters, "managers")
      if retired == 1: # their team stays, but the last of them has left theirs
        for number in [4, 2, yes, doneControl]: pair.press(number, "resigning")
      for number in [6, doneControl]: pair.press(number, "nobody retires")
      for number in [6, retired, no]: pair.press(number, "changing one's mind")
      for number in [6, retired, yes]: pair.press(number, "retiring " & $retired)
      if pair.original.controlNumbers == [doneControl]: pair.press(doneControl, "resigned")
      for number in [6, doneControl]: pair.press(number, "those who are left")
      pair.press(5, "a holiday")
      if pair.original.has(doneControl): pair.press(0, "choosing a team")
      pair.press(yes, "a holiday, yes")
      require pair.press(doneControl, "leaving").isSome
      pair.compareEverything(menuScratch)

suite "the menu of options":
  test "shows the credits":
    let pair = newMenuPair(mainMenu)
    pair.begin(optionsAt, noRegisters, "options")
    pair.press(1, "credits")
    for page in 2 .. creditsPages: pair.press(2, "credits, page " & $page)
    for page in 2 .. creditsPages: pair.press(1, "credits, back from " & $page)
    pair.press(doneControl, "credits, done")
    pair.press(2, "fan club")
    pair.press(doneControl, "fan club, done")
    require pair.press(doneControl, "leaving").isSome
    pair.compareEverything(menuScratch)

  test "saves the game and offers to quit":
    let pair = newMenuPair(mainMenu)
    pair.begin(optionsAt, noRegisters, "options")
    pair.press(0, "saving")
    pair.press(no, "not quitting")
    pair.press(0, "saving again")
    pair.press(yes, "quitting")
    for player in [pair.original, pair.port]:
      check player.pressLast(doneControl).reason == exited
    pair.close
