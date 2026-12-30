## How days, seasons and their ends go in a world, against the original.

import std/[options, os, random]
import helpers/[displays, known_runs, lone_days, new_worlds, original_alone, prepared_teams, states,
                suites, world_days]
import host/[addresses, computer, live_competitions, live_game, original_year, page_display,
             processor]
import original_saves/original_memory
import play/days/[everybody, football_year, season_end]
import sim/[lists, players]
import ui/lettering
import sim/games except Player
import world/worlds except Player
from helpers/walks import appoint, brentford, chelsea
from helpers/player import computer, gameFolder

# --- Days ---
# The course of the days in a world, against that in the original.

const
  firstMatches = Date(year: 1997, month: 8, day: 9)
  day = Date(year: 1998, month: 2, day: 28)

func registers(date: Date): seq[(Register, int)] =
  @[(eax, date.day), (edx, date.month), (ebx, date.year - firstYear)]

proc compareDays(path: string; daysOfMonth: seq[int];
                 prepare: proc (memory: OriginalMemory) = nil) =
  ## Compare what both years know of some days, and how they go on to the next one.
  let days = newWorldDays(path, prepare)
  let hosted = days.hosted.newOriginalYear(days.hosted.newHostDisplay)
  let own = newPeople(days.world, days.display, allBugs).newWorldYear
  for day in daysOfMonth:
    days.goTo(day)
    let today = days.world.game.today.get
    var (expected, found) = (hosted.readDay, own.readDay)
    expected.plan = found.plan # that is on the stack of the original
    check found == expected
    check own.hasPersonalMatch(today) == hosted.hasPersonalMatch(today)
    let expectedOutlook = new Outlook
    let foundOutlook = new Outlook
    days.compareStep("the outlook of " & $today,
                     proc () = expectedOutlook[] = hosted.lookAhead(today),
                     proc () = foundOutlook[] = own.lookAhead(today))
    check foundOutlook[] == expectedOutlook[]
    days.compareStep("the next matches on " & $today, tellNextMatchesAt,
                     proc () = own.perform(nextMatchesAreTold))
    days.compareStep("the results of " & $today, moveMatchesAt,
                     proc () = own.perform(matchesAreMoved), today.registers)
    days.compareStep("after " & $today, proc () = hosted.turnPage(today),
                     proc () = own.turnPage(today))
  days.close

proc compareQuietDays(path: string; daysOfMonth: seq[int]) =
  ## Compare the steps about matches on days that have none.
  let days = newWorldDays(path)
  let own = newPeople(days.world, days.display).newWorldYear
  for day in daysOfMonth:
    days.goTo(day)
    let today = days.world.game.today.get
    check days.world.calendar.fixturesOn(today).len == 0
    for next in [matchesAreMoved, matchesArePlayed, tablesAreOrdered, moreMatchesAreMoved]:
      let step = next
      let (start, registers) = step.findRoutine(today)
      days.compareStep($step & " on " & $today, start, proc () = own.perform(step), registers)
  days.close

proc appointTwo(memory: OriginalMemory) =
  memory.appoint(chelsea, 0)
  memory.appoint(brentford, 1)

proc compareShopping(path: string; daysOfMonth: seq[int]) =
  ## Compare the days on which managers hear of the deadlines, and what clubs do then.
  const seed = 11
  let days = newWorldDays(path, appointTwo)
  let own = newPeople(days.world, days.display,
                      allBugs).newWorldYear
  for day in daysOfMonth:
    days.goTo(day)
    days.compareStep("the shopping of day " & $day, goShoppingAt,
                     proc () = own.perform(clubsLookForPlayers), seed = some(seed + day))
  days.close

proc announceNothing(memory: OriginalMemory) =
  ## Let nobody know yet when the season begins.
  for match in memory.readFixtures(firstMatches):
    var unknown = match
    unknown.isAnnounced = false
    memory.changeFixture(unknown)

suite "the days of a world":
  test "are those of the original when nobody plays":
    compareDays(seasonFolder / "1998-02", @[9, 28])
    compareDays(seasonFolder / "1998-05", @[30, 31])
    compareDays(seasonFolder / "1998-06", @[2, 29, 30])

  test "are those of the original when a person plays":
    compareDays(mainMenu.makePath, @[16, 17, 25, 31])

  test "need nothing about matches when there are none":
    compareQuietDays(mainMenu.makePath, @[16, 17, 25])
    compareQuietDays(seasonFolder / "1998-02", @[5, 27])

  test "are those of the original when somebody waits for a match":
    compareDays(seasonFolder / "1997-11", @[1, 8, 9, 19], appointTwo)
    compareDays(mainMenu.makePath, @[16], announceNothing)

  test "tell of the deadlines for transfers as the original does":
    compareShopping(seasonFolder / "1998-03", @[13, 27, 28])

  test "leave to others what belongs to the pages of the game":
    let days = newWorldDays(seasonFolder / "1998-02")
    days.goTo(day.day)
    let year = newPeople(days.world, days.display).newWorldYear
    year.goOnAfterStart(isSavedGame = true)
    let step = year.nextStep.get
    expect UnfinishedStep: year.playStep
    check year.nextStep == some(step)
    days.close

# --- The start of a season ---
# How a season begins in a world, against the original: what everybody has then, and what all
# competitions plan on its first day.

const
  pointsAt = [0x1F'u32, 0x23]
  cancelledAt = 0xD9'u32 ## in a club
  closeSeasonAt = 0xA44971'u32.listed
  firstDay = Date(year: 1998, month: 7, day: 16)
  newLeagues = {netherlands, belgium, portugal}

proc giveTraces(memory: OriginalMemory) =
  ## Let each manager have points of both kinds, and all clubs have cancelled a friendly match.
  for number in 0 ..< memory.countManagers:
    for start in pointsAt:
      memory.write(ManagerId(number).placeOf.address + start, int32(number + 9))
  for id in memory.readGame.clubs.ids: memory.write(id.placeOf.address + cancelledAt, 1'u8)
  memory.write(closeSeasonAt, 1'u8)

proc beginSeason(days: WorldDays; where: string; hasEnded: bool) =
  ## Compare the steps that only the first day of a season has, or that have most to do then.
  let doors = days.newPhotoDoors
  let year = newPeople(days.world, days.display, allBugs).newWorldYear(doors)
  days.compareStep(where & ", everybody", startSeasonAt,
                   proc () = year.perform(newSeasonBegins))
  if hasEnded: # else clubs still know how far they came in the last one
    days.compareStep(where & ", competitions", playTodayAt,
                     proc () = year.perform(competitionsGoOn))

suite "a season of a world":
  comparedTest "begins as in the original":
    for (path, seasons) in {mainMenu.makePath: 1, mainMenu.makePath: 2,
                            seasonFolder / "1998-05": 2}:
      let begun = seasons
      let days = newWorldDays(path, proc (memory: OriginalMemory) =
        memory.giveTraces
        if begun == 1: memory.leadCountry
        memory.write(seasonCountAt, uint8(begun))
        memory.setToday(firstDay))
      days.beginSeason(path & " for the time " & $seasons, hasEnded = false)
      days.close

  comparedTest "begins after another one, with what the competitions plan":
    let path = {france, italy, spain}.seasonsFolder / "1998-07-16"
    if not fileExists(path): skip()
    else:
      let days = newWorldDays(path)
      days.beginSeason(path, hasEnded = true)
      days.close

  comparedTest "begins in a game that was created without the original":
    let days = newWorldDays(NewGame(leagues: newLeagues, luck: usualLuck))
    days.beginSeason("the first season", hasEnded = true)
    days.close

# --- Whole days ---
# Whole days of a world, against those of the original alone.

const count = 2 ## days; for more, and for those of a new game, see `world_beside.nim`

proc playDays(beside: Beside) =
  for day in 1 .. count:
    checkpoint beside.days.world.game.today.get.nameOf
    beside.playDay
  beside.days.close

suite "whole days of a world":
  for month in ["1997-11", "1998-03"]:
    test "are those of the original in the middle of a season, " & month:
      if fileExists(seasonFolder / month):
        newWorldDays(seasonFolder / month).goOnWithDays.playDays
      else: skip()

# --- Season ends ---
# Players, managers and clubs to whom a lot happens at the end of a season.

const
  isCloseSeasonAt = 0xA44971'u32.listed
  (crowdCountAt, crowdSumAt) = (0x3D1'u32, 0x3D2'u32)

func listOldest(game: Game): seq[PlayerId] =
  ## Those who will soon stop.
  const oldAge = 36
  result = @[]
  for id, player in game.players:
    if player.age(game.today.get) >= oldAge: result.add id

proc varyClubs*(memory: OriginalMemory) =
  ## Give clubs all sorts of names, money, grounds and crowds, and some of them people as managers,
  ## who want players that will soon stop.
  var random = initRand(7)
  memory.write(isCloseSeasonAt, 0'u8)
  let game = memory.readGame
  var wishes = initRand(8)
  let old = game.listOldest
  var led: seq[ClubId]
  for _ in 1 .. 4: led.add memory.letPeopleLead(game, random)
  for id, original in game.clubs:
    var club = original
    if random.rand(1) == 0: club.reputation = random.rand(20)
    if random.rand(3) == 0: club.extraReputation = random.rand(-3 .. 3)
    club.personality = random.rand(255)
    club.ticketHolders = random.rand(1000)
    if id in led:
      for place in club.shortlist.mitems: place.player = some(wishes.sample(old))
    if random.rand(1) == 0: club.cash = random.rand(-1e6 .. 3e7)
    if random.rand(2) == 0: club.capacity = random.rand(1000 .. 90000)
    if random.rand(2) == 0: club.following = random.rand(60)
    if random.rand(2) == 0 and club.division.isSome:
      club.lastDivision = some(CompetitionId(int(club.division.get) + random.rand(-1 .. 1)))
    memory.writeClub(id, club)
    let record = clubTable.start.listed + Address(int(id) * clubTable.size)
    let matches = random.rand(30)
    memory.write(record + crowdCountAt, uint8(matches))
    let crowd = club.capacity * random.rand(80 .. 100) div 100
    memory.write(record + crowdSumAt, int32(matches * crowd))

proc varyManagers*(memory: OriginalMemory; seasonsBegun: int) =
  ## Let them have any success and age, but only some be old. A few lead a country, or did play.
  const oldAge = 45
  var random = initRand(5)
  memory.write(seasonCountAt, uint8(seasonsBegun))
  for id, original in memory.readGame.managers:
    var manager = original
    manager.points = random.rand(250_000)
    manager.reputation = random.rand(1 .. 200)
    manager.monthPoints = 1 + int(id) mod 20
    manager.yearsInGame = if random.rand(9) == 0: random.rand(oldAge) else: random.rand(9)
    if manager.human.isNone and random.rand(9) == 0: manager.hasRetired = true
    memory.writeManager(id, manager)

proc varyPlayer(player: var Player; random: var Rand) =
  ## Give him what is rare: a short season, much or little talent, somebody who wants him, or years
  ## and influence enough to manage a team.
  if random.rand(2) == 0:
    player.usualLevel = random.rand(-20 .. 180)
    player.settled = random.rand(8)
  if random.rand(3) == 0: player.born.year -= random.rand(15)
  if random.rand(3) == 0: player.transferStatus = TransferStatus.undecided.after(random.rand(5))
  if random.rand(9) == 0: player.endsCareer = true
  if random.rand(3) == 0:
    let games = random.rand(1 .. 30)
    player.domesticSeason.games = games
    player.domesticSeason.ratingSum = random.rand(5 * games .. 9 * games)
  if random.rand(1) == 0: player.attributes[influence] = random.rand(1 .. 20)
  if random.rand(9) == 0: player.positions[goalkeeper] = 1
  if random.rand(1) == 0: player.caps = random.rand(90)

proc wearOut(player: var Player; random: var Rand) =
  ## Let him have played too much, for his country too, and never recover.
  player.born.year -= random.rand(8 .. 15)
  player.nationalSeason.games = random.rand(1 .. 9)
  player.endsCareer = random.rand(1) == 0
  player.suitors = 0

proc varyPlayers*(memory: OriginalMemory) =
  ## Let much happen to many players. Some lead a team themselves. Many from the neighbors of
  ## England and Scotland stop, and some others.
  var (random, wear) = (initRand(12), initRand(3))
  let game = memory.readGame
  let neighbors = game.leagues[england].nations[2 .. 3]
  for id, original in game.players:
    var player = original
    player.varyPlayer(random)
    if player.nation.get in neighbors or wear.rand(9) == 0: player.wearOut(wear)
    memory.writePlayer(id, player)

# --- The end of a season ---
# The end of a season in a world, against the original.

const
  (printRetired, isPrinted) = (0x4785F'u32, 0x47864'u32)
    ## Between these the original prints who retires, where nobody ever sees it.
  (playsEngland, playsScotland) = (playedAt, playedAt + 1)

proc varyAll(memory: OriginalMemory; seasonsBegun: int) =
  ## Let much happen to everybody, and two people more lead a club.
  memory.varyPlayers
  memory.varyManagers(seasonsBegun)
  memory.varyClubs
  memory.appoint(chelsea, 0)
  memory.appoint(brentford, 1)

proc compareEnd(month: string; prepare: proc (memory: OriginalMemory)): int =
  ## Returns how many pages there were.
  let days = newWorldDays(seasonFolder / month, proc (memory: OriginalMemory) =
    memory.clearSpareRecord
    memory.prepare)
  for routine in [showProgressAt, planAllSquadsAt]:
    days.hosted.standInFor(routine, proc (computer: Computer; registers: Registers): int32 = 0)
  days.hosted.onReaching(printRetired, proc (computer: Computer) =
    computer.processor[eip] = isPrinted.listed)
  let people = newPeople(days.world, days.display, allBugs)
  result = days.compareStep("the end of the season", endSeasonAt, proc () = people.letYearPass)
  days.close

func isAsGood(manager: Manager; player: players.Player): bool =
  ## Can he do at least as much as he could as a player?
  const luck = 1 .. 120
  let talent = player.potential div 5
  manager.motivation - talent - 2 * player.attributes[influence] in luck and
    manager.judgement - talent - 2 * player.attributes[adaptability] in luck

proc checkSkills(month: string) =
  ## Let players become managers without the original's mistake.
  let start = restoreFrom(seasonFolder / month)
  start.computer.memory.varyPlayers
  start.computer.memory.varyManagers(seasonsBegun = 3)
  let world = start.readWorld
  var managers: List[PlayerId, Option[ManagerId]]
  for player in world.game.players.items: managers.add player.manager
  world.newPeople(newQuietDisplay(readGameFonts().measure)).endSeason
  var newManagers = 0
  for id, player in world.game.players:
    if player.manager.isNone or player.manager == managers[id]: continue
    inc newManagers
    check world.game.managers[player.manager.get].isAsGood(player)
  check newManagers > 0

suite "the end of a season in a world":
  comparedTest "is that of the original":
    check compareEnd("1998-06", proc (memory: OriginalMemory) =
      memory.varyAll(seasonsBegun = 3)) > 0
  comparedTest "is that of the original with the leagues of Scotland and not of England":
    check compareEnd("1997-11", proc (memory: OriginalMemory) =
      memory.varyAll(seasonsBegun = 1) # with people who lead clubs of England
      memory.write(playsEngland, 0'u8)
      memory.write(playsScotland, 1'u8)) > 0
  test "makes managers of players who are as good as they were":
    checkSkills("1998-06")
