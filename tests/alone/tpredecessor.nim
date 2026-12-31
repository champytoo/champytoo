## Saved games of CM2 95/96 and 96/97, and the cups that go on as they began them.

import std/[algorithm, options, os, sequtils, strutils]
import helpers/[displays, folders, invented_worlds, suites]
import io/[bytes, game_files]
import original_saves/[original_folder, stored_games]
import play/[doors, everybody]
import play/competitions/[cups, groups, organizer]
import play/days/football_year
import sim/[calendar, random, teams]
import sim/competitions/former_cups
import sim/countries/tournaments
import sim/managers/manager_tables
import sim/teams/formations
import ui/lettering
import world/[game_store, soundness]
import sim/start/entries

# --- Files ---
# A tiny game as 96/97 would save it: a league of two clubs, a player and a manager. That of 95/96
# is the same without what is new in 96/97, but it has competitions that are gone since.

const
  slot = 3
  slotName = "The lads"
  (footballers, schoolboys, englishTeam, dutchTeam, adaTown, babbage) = (0, 1, 2, 3, 4, 5)
  teamNames = ["Free Transfer", "Schoolboy", "England", "Holland", "Ada Town", "Babbage"]
  (firstNameOfAll, familyNameOfAll) = ("Grace", "Hopper")
  (clubKind, nationKind, firstNameKind, familyNameKind, placeKind) = (1, 2, 3, 4, 5)
  oddKind = 6 ## of a few texts, which only 95/96 has
  europeNumber = 1103
  sentence = "0001A<T>Kick-off"
  (league, angloItalianCup, europeanGroups) = (0, 1, 2)
  (competitionSize, tablesAt, winPointsAt, roundsAt) = (0x7BC, 0x37, 0x3A, 0x65E)
  noRound = '\xFF' ## after the last one
  (tableSize, firstLine, lineSize) = (0x711, 8, 72)
  sheet = (at: 0x344, size: 1056, matches: 0x41E) ## with the matches of a day

type
  Place = tuple[at: int, value: int] ## a number of two bytes in a record
  Program = enum
    from9596, from9697

func onlyIn(program: Program; earlier, later: int): int =
  ## A number that is another one in 95/96.
  if program == from9596: earlier else: later

func storedBy(record: string; program: Program; newPlaces: openArray[Slice[int]]): string =
  ## A record of 96/97 as a program would save it. 95/96 has no bytes at the new places.
  if program == from9697: return record
  result = ""
  for place, value in record:
    if not newPlaces.anyIt(place in it): result.add value

func stored(text: string; program: Program): string =
  ## With its length in front, which has only one byte in 95/96.
  let length = char(text.len)
  if program == from9596: length & text else: length & "\0" & text

func newRecord(size: int; places: openArray[Place]): string =
  result = newString(size)
  for place in places: result.write(place.at, int16(place.value))

func counted(records: openArray[string]): string =
  result = newString(sizeof(uint16))
  result.write(0, uint16(records.len))
  result.add records.join

func storeNames(program: Program): string =
  var names: seq[string]
  func name(text: string; kind, owner: int): string =
    result = newRecord(11, [(5, owner), (7, 0), (9, 1)])
    result[4] = char(kind)
    result = stored(" " & text, program) & result
  for team, text in teamNames:
    names.add text.name(if team in [englishTeam, dutchTeam]: nationKind else: clubKind, team)
  names.add firstNameOfAll.name(firstNameKind, englishTeam)
  names.add familyNameOfAll.name(familyNameKind, englishTeam)
  names.add sentence.name(program.onlyIn(oddKind, placeKind), 0)
  var positions = newString(program.onlyIn(12500, 13000) * sizeof(uint16))
  for number in 0 .. names.high: positions.write(number * sizeof(uint16), uint16(number))
  names.counted & positions

func yearOf(program: Program): int = program.onlyIn(1999, 2001)

func storeFacts(program: Program): string =
  ## The 8th of September, in a season that ends with the World Cup, or with the European
  ## Championship for 95/96.
  let year = yearOf(program) - 1900
  let days = [6, 0, 5, 8, 9, year, year, 96]
  result = newString(program.onlyIn(433, 434))
  for place, value in days: result[place] = char(value)
  result[429] = '\1' # England's leagues are played

func storeTeam(team: int; program: Program): string =
  let nation = case team
    of englishTeam, dutchTeam: europeNumber
    of adaTown, babbage: englishTeam
    else: -1
  result = newRecord(0x41C, [(0x10, nation), (0x12, 14)])
  for link in [0x19, 0x1B]: result.write(link, int16(-1)) # its managers
  for place in 0 ..< 33: result.write(0xA8 + 2 * place, int16(-1))
  result[0x34] = '\8' # 4-4-2
  result.write(0x12F, uint8(6)) # what 95/96 and 96/97 do not call the same
  result[0x35] = '\1' # a direct style
  result.write(0x46, int32(1_250_000)) # its cash
  result.write(0x41A, int16(123)) # the last number
  let names = [teamNames[team], teamNames[team], "Somewhere", "The Meadow"]
  let record = result.storedBy(program, [0x14 .. 0x15, 0x4D .. 0x56])
  result = names.mapIt(it.stored(program)).join & record

func storePlayer(program: Program): string =
  ## She earns 2500 a week at Ada Town.
  const (nobody, wageAt) = (-1, 0x47)
  result = newRecord(0x151, [(0x8, englishTeam), (0x12, adaTown), (0x14, nobody),
                             (0xA2, nobody)])
  result.write(wageAt, int32(2500))
  result = stored(firstNameOfAll, program) & stored(familyNameOfAll, program) &
    result.storedBy(program, [0x2E .. 0x2E, 0x5C .. 0x5C, 0x75 .. 0x75])

func storePerson(): string =
  ## Somebody who leads Ada Town in 95/96. All links of theirs that are 0 lead to somebody else.
  result = ["Grace", "Smith"].mapIt(it.stored(from9596)).join
  result.add newRecord(0x26, [(0x8, englishTeam), (0xC, adaTown), (0xE, -1)])

func store(record: string; names: openArray[string]; program: Program): string =
  ## A competition. 95/96 had no photos for them.
  result = names.mapIt(it.stored(program)).join
  if program == from9697: result.add stored("", program)
  result.add record.storedBy(program, [0x10 .. 0x13])

func storeLeague(program: Program): string =
  ## Its table is the first one.
  result = newString(competitionSize)
  (result[tablesAt], result[winPointsAt], result[roundsAt]) = ('\1', '\3', noRound)
  result = result.store(["FCP", "EPR", "Premier", "Premier League"], program)

func storeAngloItalianCup(): string =
  ## Two clubs are in it.
  const entrants = [adaTown, babbage]
  result = newString(competitionSize)
  for line, club in entrants: result.write(0x40 + 2 * line, int16(club))
  result[0x130] = char(entrants.len)
  result[roundsAt] = '\x2A' # a match in the groups
  result[roundsAt + 7] = noRound
  result = result.store(["AIC", "EAC", "Ang/Ita Cup", "Anglo-Italian Cup"], from9596)

func storeEuropeanGroups(): string =
  ## Two groups, with the second table and the third.
  result = newString(competitionSize)
  for (place, value) in [(0x14, 3), (tablesAt, 2), (0x39, 1), (winPointsAt, 3)]:
    result[place] = char(value)
  result[roundsAt] = noRound
  result = result.store(["ECQ", "ECQ", "E/Champ", "Qualifying"], from9596)

func storeTable(): string =
  ## Ada Town has won at home, 3-1.
  const clubs = 25
  result = newString(tableSize)
  result[2] = '\2' # clubs
  result[3] = '\2' # matches for each in the season
  for line, club in [adaTown, babbage]:
    let start = firstLine + line * lineSize
    result.write(start, int16(club))
    result[start + 3] = '\1'
  for (place, value) in [(4, 1), (7, 3), (9, 1), (0x12, 3)]: result[firstLine + place] = char(value)
  for (place, value) in [(0xD, 1), (0xE, 1), (0x10, 3)]:
    result[firstLine + lineSize + place] = char(value)
  for line in 2 ..< clubs: result.write(firstLine + line * lineSize, int16(-1))

func storeGroup(points: int): string =
  ## A group in which the second has so many points, and has to play for its place.
  const (secondLine, inPlayoffs) = (firstLine + lineSize, 3)
  result = newString(tableSize)
  result[2] = '\2'
  for line, team in [englishTeam, dutchTeam]:
    result.write(firstLine + line * lineSize, int16(team))
  result[secondLine + 2] = char(inPlayoffs)
  result[secondLine + 7] = char(points)

func storeCompetitions(program: Program): string =
  const tableCount = 75
  var competitions = @[storeLeague(program)]
  var tables = @[storeTable()]
  if program == from9596:
    competitions.add [storeAngloItalianCup(), storeEuropeanGroups()]
    tables.add [storeGroup(points = 4), storeGroup(points = 9)]
  counted(competitions) & tables.join & newString((tableCount - tables.len) * tableSize)

func storeCalendar(program: Program): string =
  ## With 95/96, two matches of the Anglo-Italian Cup in October, one of them played.
  const (sheetOfDayAt, sheetCount, day, month) = (2 * (10 * 13 + 10), 200, 10, 10)
  result = newString(sheet.at + sheetCount * sheet.size + 32 * 13 * 30)
  if program == from9697: return
  for place in countup(0, 0x33E, 2): result.write(place, int16(-1))
  result.write(sheetOfDayAt, int16(0))
  result.write(0x340, int16(1)) # one sheet is used
  for number in 0 .. 1:
    let start = sheet.at + 14 * number
    result[start] = char(angloItalianCup)
    for (place, club) in [(2, adaTown), (4, babbage), (6, adaTown)]:
      result.write(start + place, int16(club))
    result[start + 13] = char(number) # Is it played?
  (result[sheet.at + 0x41A], result[sheet.at + 0x41B]) = (char(day), char(month))
  result.write(sheet.at + 0x41C, int16(yearOf(program) - 1900))
  result.write(sheet.at + sheet.matches, int16(2))

proc storeGame(program = from9697): string =
  ## A folder with it.
  let folder = newFolder()
  proc keep(file, contents: string) =
    writeFile(folder / file.toUpperAscii & $slot & ".SVG", contents)
  let teams = toSeq(0 .. teamNames.high)
  keep("nmdata", storeNames(program))
  keep("gndata", storeFacts(program))
  keep("fxdata", storeCalendar(program))
  keep("trdata", newString(2000 * 17 + 2 + 250 * program.onlyIn(693, 713) + 2))
  keep("awdata", newString(16 * 79 + 12 * 16))
  keep("cpdata", storeCompetitions(program))
  keep("tmdata", teams.mapIt(it.storeTeam(program)).counted &
    newString(program.onlyIn(1075, 1100) * 2))
  keep("pldata", counted([storePlayer(program)]))
  let people = if program == from9596: @[storePerson()] else: @[]
  keep("mgdata", people.counted & char(people.len) &
    newString(8 * program.onlyIn(0x868, 0x89B)))
  for (file, size) in {"clhist": program.onlyIn(1075, 1100) * 15 * 0xF3, "plhist": 3500 * 30 * 22,
                       "mghist": 250 * 500 * 48, "mchfax": 3250 * 0x700}:
    keep(file, newString(size))
  writeFile(folder / "GAMES.IDX", '\0'.repeat(slotNameSize * (slot - 1)) &
    slotName.alignLeft(slotNameSize, '\0'))
  folder

proc importOnly(folder: string): World =
  ## The only game in a folder.
  readOriginalGame(folder, folder.listOriginalGames[0], openOfficial(inventedFolder),
                   Random(state: 1))

suite "a saved game of 96/97":
  let folder = storeGame()
  let world = folder.importOnly
  template game: untyped = world.game

  test "is found by its name and date":
    let found = folder.listOriginalGames
    check found.len == 1
    check (found[0].slot, found[0].name) == (slot, slotName)
    check found[0].date == some(Date(year: 2001, month: 9, day: 8))

  test "is the same in a ZIP file":
    let zip = newFolder() / "saves.zip"
    folder.zipFolder(zip)
    check zip.listOriginalGames == folder.listOriginalGames
    check zip.importOnly.game == game

  test "keeps its people, clubs and tables":
    check world.findFault == ""
    check (game.season, game.firstSeason) == (2001, 1996)
    let club = game.clubs[ClubId(adaTown)]
    check (club.englishShortName, club.ground) == ("Ada Town", "The Meadow")
    check club.nation == some(ClubId(englishTeam))
    check club.cash == 1_250_000
    let player = game.players[PlayerId(0)]
    check (player.firstName, player.secondName) == (firstNameOfAll, familyNameOfAll)
    check player.club == some(ClubId(adaTown))
    check player.wage == 2500
    let lines = world.campaigns[CompetitionId(0)].tables[0].lines
    check lines[0].club == ClubId(adaTown)
    check (lines[0].played, lines[0].points, lines[0].home.scored) == (1, 3, 3)
    check (lines[1].points, lines[1].away.conceded) == (0, 3)

  test "gets the numbers that 97/98 has for formations, styles and regions":
    let club = game.clubs[ClubId(adaTown)]
    check allFormations[club.formation].name == formationWith442
    check club.style == 2 # direct
    check club.region == 17 # Russia, which was the 14th

  test "gets what 96/97 did not know":
    check game.clubs[ClubId(dutchTeam)].nationality == "Dutch"
    check game.players[PlayerId(0)].hasWorkPermit
    check game.clubs[ClubId(adaTown)].following == 1 # so that somebody comes to its matches
    let youngMatches = game.famous[under21Matches] # which must not be those of another one
    check game.competitions[youngMatches].name == "Under 21 Match"
    check world.campaigns.len == game.competitions.len
    for team in [footballers, schoolboys]: check not game.isReal(ClubId(team))
    for name in ["Minor Team", "Retired", "Non League"]:
      check game.clubs.items.anyIt(it.longName == name)
    check game.clubsByName.len == game.clubs.len

  test "leaves out the sentences for the matches of 96/97":
    check world.names.names.anyIt(it.text == "Ada Town")
    check not world.names.names.anyIt("Kick-off" in it.text)

  test "cannot be read if a file is cut off":
    let damaged = storeGame()
    for file in ["PLDATA", "CPDATA", "MCHFAX"]:
      let path = damaged / file & $slot & ".SVG"
      let whole = readFile(path)
      writeFile(path, whole[0 .. ^2])
      expect SavedGameError: discard damaged.importOnly
      writeFile(path, whole)

suite "a saved game of 95/96":
  let folder = storeGame(from9596)
  let world = folder.importOnly
  template game: untyped = world.game
  func likedFormation(world: World): FormationName =
    allFormations[world.game.clubs[ClubId(adaTown)].currentFormation].name

  test "is told from the others by itself":
    check folder.listOriginalGames[0].version.get == version9596
    check storeGame().listOriginalGames[0].version.get == version9697

  test "keeps what 96/97 has too":
    check world.findFault == ""
    check game.today == some(Date(year: 1999, month: 9, day: 8))
    let club = game.clubs[ClubId(adaTown)]
    check (club.englishShortName, club.ground, club.cash) == ("Ada Town", "The Meadow", 1_250_000.0)
    check allFormations[club.formation].name == formationWith442
    let player = game.players[PlayerId(0)]
    check (player.firstName, player.club, player.wage) ==
      (firstNameOfAll, some(ClubId(adaTown)), 2500.0)
    let lines = world.campaigns[CompetitionId(league)].tables[0].lines
    check (lines[0].club, lines[0].points) == (ClubId(adaTown), 3)

  test "had another formation where 96/97 has one with three strikers":
    check world.likedFormation == sweeperWith352
    check storeGame().importOnly.likedFormation == formationWith3133

  test "gets what it did not know":
    check game.clubs[ClubId(dutchTeam)].developed == 3 # as poor as its region, by its number
    check game.hasForeignerRule

  test "does not take a person for a player, or link them to a club that is none":
    let person = game.managers[game.humans[HumanId(0)].manager]
    check (person.club, person.secondName) == (some(ClubId(adaTown)), "Smith")
    check person.player.isNone
    check person.favoriteClub.isNone and person.lastClub.isNone and person.lastNationalTeam.isNone

  test "loses the matches to come of a cup that is gone":
    let cup = CompetitionId(angloItalianCup)
    check world.campaigns[cup].entrants.len == 0
    let left = world.calendar.fixturesOn(Date(year: 1999, month: 10, day: 10))
    check left.len == 1 and left[0].isPlayed

  test "sends the best of those to a tournament who still had to play for it":
    let cup = CompetitionId(europeanGroups)
    check world.campaigns[cup].tables.mapIt(it.lines[1].fate) == [cannotGoUp, goesUp]
    check game.competitions[cup].lastMatch == game.today # so that the finals are drawn tomorrow

  test "leaves them as they are in a season without that tournament":
    let later = storeGame(from9596)
    let path = later / "GNDATA" & $slot & ".SVG"
    var facts = readFile(path)
    for place in 5 .. 6: facts[place] = char(yearOf(from9596) + 1 - 1900)
    writeFile(path, facts)
    let tables = later.importOnly.campaigns[CompetitionId(europeanGroups)].tables
    check tables.mapIt(it.lines[1].fate) == [inPlayoffs, inPlayoffs]

# --- Cups ---
# Three cups and the World Cup had other rounds in 95/96 and 96/97. A season is begun here as 96/97
# would have.

proc newWorldOf(season: int): World =
  let files = openOfficial(inventedFolder)
  let season = DatabaseSeason(first: season, inFiles: 1997)
  create(NewWorld(leagues: {england}, random: Random(state: 1997),
                  readOfficial: proc (name: string): string {.gcsafe.} =
    if name == seasonFile: season.toSeasonFile else: files(name)))

proc takeFixtures(world: World; cup: CompetitionId): seq[Fixture] =
  ## Take all matches of a cup out of the calendar.
  result = @[]
  for month in 1 .. 12:
    for day in 1 .. monthDays(world.game.season, month):
      let date = Date(year: world.game.season + ord(month < 7), month: month, day: day)
      for fixture in world.calendar.fixturesOn(date).reversed:
        if fixture.competition != cup: continue
        result.add fixture
        world.calendar.remove(date, fixture.place)

proc beginAsBefore(organizer: Organizer; plan: CupPlan) =
  ## Begin the season of a cup once more, by a plan of 96/97.
  let (world, cup) = (organizer.world, organizer.game.famous[plan.cup])
  discard world.takeFixtures(cup)
  var clubs = organizer.entrantsOf(cup)
  for id, club in organizer.game.clubs:
    if organizer.game.isReal(id) and not club.isNational and id notin clubs: clubs.add id
  clubs.setLen(plan.teams)
  organizer.startSeason(cup, clubs)
  organizer.planRounds(cup, plan.rounds)
  if plan.groups.isSome:
    organizer.setGroupCount(cup, 4)
    organizer.prepareGroups(cup, plan.groups.get)
  world.campaigns[cup].seeds = clubs[0 ..< 8].mapIt(Seed(team: it, group: 1))
  organizer.playOn(plan)

proc moveWorldCup(organizer: Organizer) =
  ## Give the World Cup, which is drawn, the days that it had in 96/97.
  let (world, cup) = (organizer.world, organizer.game.famous[worldCup])
  const lastOfGroups = 13
  var rounds: seq[PlannedRound]
  for day in 7 .. 20: rounds.add planned(firstPhase, day, 6, noDecider, lastOfGroups + 1)
  for day in 22 .. 25: rounds.add planned(secondPhase, day, 6, suddenDeath, 18)
  for day in 29 .. 30: rounds.add planned(quarterFinal, day, 6, suddenDeath, 20)
  rounds.add [planned(semiFinal, 3, 7, suddenDeath, 22),
              planned(thirdPlacePlayoff, 6, 7, suddenDeath), planned(final, 7, 7, suddenDeath)]
  organizer.planRounds(cup, rounds)
  for fixture in world.takeFixtures(cup):
    var moved = fixture
    moved.round = min(fixture.round, lastOfGroups)
    moved.date = organizer.game.competitions[cup].rounds[moved.round].date.get
    world.calendar.add moved
  template finals: untyped = organizer.game.competitions[cup]
  finals.lastMatch = finals.rounds[lastOfGroups].date
  world.hostGrounds = @[] # which 96/97 did not know

suite "a season that 96/97 began":
  let world = newWorldOf(2001) # so that the World Cup ends it
  let display = newQuietDisplay(readGameFonts().measure)
  let doors = newDoors()
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard
  let year = world.newPeople(display).newWorldYear(doors)
  template game: untyped = world.game
  proc playUntil(date: Date) =
    year.playUntil(proc (step: DayStep): bool = game.today.get >= date)

  year.goOnAfterStart(isSavedGame = false)
  playUntil(game.today.get.dayAfter)
  let organizer = world.newOrganizer(display, doors)
  let today = game.today
  game.today = some(seasonStart.dateIn(game.season)) # as cups are drawn on that day
  for plan in formerPlans: organizer.beginAsBefore(plan)
  game.today = today

  test "goes on as it began":
    playUntil(Date(year: 2002, month: 1, day: 10))
    check world.campaigns[game.famous[championsLeague]].tables.allIt(it.isOver)
    organizer.moveWorldCup
    playUntil(Date(year: 2002, month: 7, day: 12))
    check world.findFault == ""
    for cup in formerPlans.mapIt(it.cup) & worldCup:
      let finals = world.campaigns[game.famous[cup]].finals
      check finals[0].year == 2002 and finals[0].winner.isSome and finals[0].runnerUp.isSome

  test "is followed by one of 97/98":
    playUntil(Date(year: 2002, month: 7, day: 18))
    for plan in formerPlans:
      check game.planNow(plan).rounds == plan.rounds # no other plan has as many rounds
      check game.competitions[game.famous[plan.cup]].rounds.len != plan.rounds.len
    check game.competitions[game.famous[championsLeague]].groups == 6
    check world.campaigns[game.famous[championsLeague]].tables.allIt(it.pointsPerWin == 3)
    check world.findFault == ""

# --- Qualifiers ---
# 95/96 drew eight groups of European countries, where there are nine now.

proc playQualifiers(season: int; cup: FamousCompetition): World =
  ## A season with only eight groups in the qualifiers, until the finals are drawn.
  const drawn = on(1, 4)
  result = newWorldOf(season)
  let display = newQuietDisplay(readGameFonts().measure)
  let doors = newDoors()
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard
  let year = result.newPeople(display).newWorldYear(doors)
  year.goOnAfterStart(isSavedGame = false)
  while result.game.today.get < drawn.dateIn(season):
    try: year.playStep
    except UnfinishedStep: year.goOn(year.nextStep.get)
    let id = result.game.famous[cup]
    if result.game.competitions[id].groups != 9 or result.game.today.get.month != 7: continue
    let without = result.campaigns[id].tables[^1].lines.mapIt(it.club)
    if ClubId(0) in without: continue # so nothing is drawn yet
    for fixture in result.takeFixtures(id).reversed:
      if fixture.teams[homeSide] notin without: result.calendar.add fixture
    result.newOrganizer(display, doors).setGroupCount(id, 8)

suite "qualifiers with the groups of 95/96":
  test "send enough countries to the finals":
    for (season, qualifiers, finals, places) in [
        (1999, europeanQualifiers, europeanChampionship, 16),
        (2001, worldCupQualifiers, worldCup, 32)]:
      let world = playQualifiers(season, qualifiers)
      template game: untyped = world.game
      check game.competitions[game.famous[qualifiers]].groups == 8
      let teams = world.campaigns[game.famous[finals]].tables.mapIt(it.lines.mapIt(it.club)).concat
      check teams.deduplicate.len == places
      check teams.allIt(game.isNational(it))
      check world.findFault == ""
