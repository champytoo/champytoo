## Games from other databases than the official one of 1997/98.

import std/[options, os, sequtils, setutils, strutils, tables]
import helpers/[folders, invented_worlds, own_games, suites]
import invented/[database_files, made_up_names, made_up_teams]
import io/[databases, game_files, official_databases, official_texts]
import play/everybody
import play/days/football_year
import sim/[name_book, random, teams]
import sim/start/[entries, team_intake]
import sim/teams/team_search
import ui/[database_pages, menus, page_parts]
import world/[creation, database_drafts, game_library, new_people, soundness, worlds]
import sim/games except Table

# --- Changed databases ---
# Games from other databases than the official one: with more teams, with other names for
# countries, and with mistakes, which the player is told before a game begins.

const
  originalLimit = 2300 ## of teams
  days = 40
  premier = "EPR"

type Change = proc (teams: var TeamList)

proc withTeams(change: Change): ReadOfficial =
  ## The files of the invented game, with other teams.
  var maker = NameMaker(random: Random(state: 1))
  var teams = maker.makeTeams
  teams.change
  let (data, others) = (teams.toDatabase(maker.random), openOfficial(inventedFolder))
  result = proc (name: string): string {.gcsafe.} = (if name == teamFile: data else: others(name))

proc withFile(file, contents: string): ReadOfficial =
  ## The same with other contents of one file.
  let others = openOfficial(inventedFolder)
  result = proc (name: string): string {.gcsafe.} = (if name == file: contents else: others(name))

proc withoutNumber(file, field: string): ReadOfficial =
  ## The same where nobody in one file has a number in a field.
  var changed = openOfficial(inventedFolder)(file).readAnyDatabase
  for row in 0 ..< changed.len: changed.write(row, field, none(int))
  withFile(file, changed.contents)

proc rename(teams: var TeamList; country, name: string) =
  ## Call a country something else, also where its clubs name it.
  for team in teams.countries.mitems:
    if team.name == country: (team.name, team.shortName) = (name, name)
  for club in teams.clubs.mitems:
    if club.home == country: club.home = name

proc leaveDivisions(teams: var TeamList; country: string; most = int.high) =
  ## So many clubs of a country are in none of its divisions any more.
  var count = 0
  for club in teams.clubs.mitems:
    if club.home != country or club.division == "" or count == most: continue
    club.division = ""
    inc count

proc beginGame(file, contents: string; clicks: varargs[int]): Clicker =
  ## Begin a new game from a database with other contents of one file.
  let folder = newFolder()
  for _, path in walkDir(inventedFolder): copyFile(path, folder / path.extractFilename)
  writeFile(folder / file, contents)
  newFolder().playUntilClosed(newAutosave(folder / "autosave"), [],
                              @[startTargets[newGameItem]] & @clicks, leaves = false,
                              gameFolder = folder, skipsNews = false).clicker

proc newWorld(files: ReadOfficial): World =
  create(NewWorld(leagues: {england}, random: Random(state: 1997), readOfficial: files))

proc begin(files: ReadOfficial): World =
  ## A game of some days with the leagues of England.
  check files.findFaults({england}).len == 0
  let world = newWorld(files)
  let year = world.newYear
  year.goOnAfterStart(isSavedGame = false)
  year.playUntil(proc (step: DayStep): bool = world.game.daysPlayed >= days)
  check world.findFault == ""
  world

suite "games from other databases":
  test "have all teams, however many there are":
    let world = withTeams(proc (teams: var TeamList) =
      for i in 1 .. originalLimit:
        teams.clubs.add Team(name: "Extra " & $i, shortName: "Extra " & $i, home: "Peru",
                             town: "Lima", ground: "Field", level: 1)).begin
    check world.game.clubs.len > originalLimit

  test "let all their players in if somebody wants that, and only some if not":
    let (count, usual) = (33_000, 5000)
    let players = openOfficial(inventedFolder)(playerFile).repeatRecords(count)
    proc countPlayers(choices: set[GameChoice]): int =
      let world = create(NewWorld(leagues: {england}, choices: choices, random: Random(state: 1),
                                  readOfficial: withFile(playerFile, players)))
      check world.findFault == ""
      world.game.players.len
    check countPlayers({}) == usual
    check countPlayers({allPlayers}) == count

  test "find countries by their other names":
    let world = withTeams(proc (teams: var TeamList) =
      teams.rename("Holland", "Netherlands")).begin
    let nation = world.game.nationOf(netherlands)
    check world.game.clubs[nation].longName == "Netherlands"

  test "leave out clubs and players from countries that are not there":
    let world = withTeams(proc (teams: var TeamList) =
      teams.countries.keepItIf(it.name != "Peru")).begin
    check world.names.index(nations).findTeam("Peru").isNone
    for id, club in world.game.clubs:
      if world.game.isReal(id) and not club.isNational: check club.nation.isSome

  test "do not need to know the reputation of anybody":
    for file in [teamFile, playerFile, managerFile]:
      discard withoutNumber(file, "Reputation").begin

  test "do not need to say which teams are of young players or of reserves":
    for field in ["Under 21", "B team ?"]: discard withoutNumber(teamFile, field).begin

  test "do not need the words for nationalities, which version 2.81 does not have":
    let teams = openOfficial(inventedFolder)(teamFile)
    let world = withFile(teamFile, teams.replace("UK description", "Something else")).begin
    let england = world.game.clubs[world.names.index(nations).findTeam("England").get]
    check england.nationality == "England" # its name

suite "mistakes in a database":
  func kinds(faults: seq[DatabaseFault]): seq[FaultKind] = faults.mapIt(it.kind)

  test "are files that are damaged, or something else":
    let whole = openOfficial(inventedFolder)(playerFile)
    for contents in ["", "no database", whole[0 .. whole.len div 2]]:
      let faults = withFile(playerFile, contents).findFaults({england})
      check faults.kinds == @[unreadableFile]
      check faults[0].name == playerFile

  test "are fields that a file lacks":
    let teams = openOfficial(inventedFolder)(teamFile)
    let faults = withFile(managerFile, teams).findFaults({england})
    check faults.kinds == @[unreadableFile]
    check "it has no field" in faults[0].reason

  test "are countries that the rules know":
    let faults = withTeams(proc (teams: var TeamList) =
      teams.countries.keepItIf(it.name != "Brazil")).findFaults({england})
    check faults.kinds == @[lacksCountry]
    check faults[0].name == "Brazil"

  test "are wrong numbers of clubs in the leagues that are chosen":
    let files = withTeams(proc (teams: var TeamList) =
      teams.clubs.delete(teams.clubs.mapIt(it.division).find(premier)))
    check files.findFaults({scotland, germany}).len == 0
    check files.findFaults({england}) ==
      @[DatabaseFault(kind: wrongClubCount, name: premier, clubs: 19, neededClubs: 20)]

  test "are told as far as there is room, and no game begins":
    let faults = repeat(DatabaseFault(kind: lacksCountry, name: "Brazil"), 9)
    let text = faults.tellFaults("New Game", "somewhere").text
    check text.count("<Brazil>") == 6
    check "3 more" in text
    let start = beginGame("PLAYERS.DB1", "no database", doneTarget, doneTarget)
    check start.findPages("PLAYERS.DB1 cannot be read").len > 0

suite "the leagues of a database":
  test "are those with enough clubs, also if some are in the wrong division":
    check openOfficial(inventedFolder).findLeagues == Country.fullSet
    let files = withTeams(proc (teams: var TeamList) =
      teams.leaveDivisions("Italy")
      teams.leaveDivisions("Spain", most = 5)
      teams.clubs[teams.clubs.mapIt(it.division).find(premier)].division = "ENL")
    check files.findLeagues == Country.fullSet - {italy}

  test "are those where at least half of the clubs in each division have players":
    let official = openOfficial(inventedFolder)
    let clubs = official(teamFile).readAnyDatabase.readTeams.filterIt(it.division == "SD3")
      .mapIt(it.team.longName)
    for (count, isThere) in [(5, true), (6, false)]:
      var players = official(playerFile).readAnyDatabase
      for row in 0 ..< players.len:
        if players.text(row, "Current Club") in clubs[0 ..< count]:
          players.write(row, "Current Club", "")
      check (scotland in withFile(playerFile, players.contents).findLeagues) == isThere

  test "are the only ones that a new game offers":
    let files = withTeams(proc (teams: var TeamList) =
      for country in homes:
        if country notin ["England", "Scotland"]: teams.leaveDivisions(country))
    let start = beginGame("TMDATA.DB1", files(teamFile), 5, escapeTarget, doneTarget)
    let pages = start.findPages("Choose Leagues to Run")
    check pages.len == 2 # without Scotland, and with it
    for league in ["English League", "Scottish League"]:
      check start.findPages(league) == pages
    for league in ["Italian League", "Belgian League"]: check start.findPages(league).len == 0

  test "are not asked for if there are none, and the player hears why":
    let files = withTeams(proc (teams: var TeamList) =
      for country in homes: teams.leaveDivisions(country))
    let start = beginGame("TMDATA.DB1", files(teamFile), doneTarget, doneTarget)
    check start.findPages("Choose Leagues to Run").len == 0
    check start.findPages("The division <EPR> has 0 clubs").len == 1

# --- Databases for 1995/96 and 1996/97 ---
# Games from the databases of the versions for 1995/96 and 1996/97, whose files are a little
# different.

const
  teamFields = {"Long Name": "UK Long Name", "Short Name": "UK Short Name", "City": "City or Area",
    "Stadium": "Stadium Name", "Standard": "Reputation", "Home Col 1": "Home Text Col",
    "Home Col 2": "Home Back Col", "Away Col 1": "Away Text Col", "Away Col 2": "Away Back Col",
    "Last Div": "Last Division", "Last Pos": "Last Position"}.toTable
  playerFields = {"Club": "Current Club", "Birth Date": "Date of Birth"}.toTable
  managerFields = {"M/Club": "Current Club", "M/Int": "National Job", "Ap/Club": "Date Joined",
    "Ap/Int": "Date Started", "Favoured": "Favoured Club", "Playing": "Playing ?",
    "Ability": "Judgement"}.toTable
    ## What the older files call a field, and what it is called now.
  lackingBefore = ["#Developed", "#Reputation"] ## of a country and of a player, in 1995/96
  lacking = ["#Unique ID", "UK description", "#Under 21", "#B team ?", "#Transfer Record",
             "#Adaptability", "#Motivating Abil", "#Board Conf.", "Contract Ends"]
  careers = "\1\0" & "\x0BPlayer,Some" & "\7England" & "\x078.12.70" & "\x5E\7Arsenal\x1E\5" &
    "\x5F\0\x20\6" & "\xFF"
    ## Two seasons with one club, without a number of caps.

func toOlder(data: string; layout: seq[string]; names: Table[string, string];
             part = 0 .. int.high; without: seq[string] = @[]): string =
  ## A part of the records of a file, as the version for 1996/97 would have them. It has no second
  ## teams.
  let database = data.readDatabase
  var older: seq[string]
  for entry in layout:
    if entry in lacking or entry in without: continue
    let isNumber = entry[0] == database_files.number
    var name = if isNumber: entry[1 .. ^1] else: entry
    for before, now in names:
      if now == name: name = before
    older.add (if isNumber: $database_files.number else: "") & name
  var records: seq[seq[Field]]
  for row in 0 ..< database.len:
    if layout == teamLayout and
        ["Under 21", "B team ?"].anyIt(database.number(row, it) != some(0)): continue
    var record: seq[Field]
    for entry in older:
      let name = entry.strip(trailing = false, chars = {database_files.number})
      let now = names.getOrDefault(name, name)
      if entry[0] == database_files.number:
        record.add field(name, database.number(row, now).get(notKnown))
      else: record.add field(name, database.text(row, now))
    records.add record
  records.toDatabase(older, isOlder = true, part)

proc writeOlderGame(folder: string) =
  ## The invented game with the files that the version for 1996/97 has.
  let read = openOfficial(inventedFolder)
  let players = read(playerFile)
  let half = players.readDatabase.len div 2
  writeFile(folder / "TMDATA.DB1", read(teamFile).toOlder(teamLayout, teamFields))
  writeFile(folder / "PLDATA1.DB1", players.toOlder(playerLayout, playerFields, 0 .. half - 1))
  writeFile(folder / "PLDATA2.DB1", players.toOlder(playerLayout, playerFields, half .. int.high))
  writeFile(folder / "MGDATA.DB1", read(managerFile).toOlder(managerLayout, managerFields))

proc writeOldestGame(folder: string) =
  ## The same with the files that the version for 1995/96 has. The Czech Republic is not there yet.
  folder.writeOlderGame
  let read = openOfficial(inventedFolder)
  let teams = read(teamFile).toOlder(teamLayout, teamFields, without = @[lackingBefore[0]])
  writeFile(folder / "TMDATA.DB1", teams.replace("Czech Republic", "Czechoslovakia"))
  writeFile(folder / "PLDATA1.DB1", read(playerFile).toOlder(playerLayout, playerFields,
    without = @[lackingBefore[1]]))
  removeFile(folder / "PLDATA2.DB1")
  writeFile(folder / "PLDATA2.DB1", read(playerFile).toOlder(playerLayout, playerFields, 0 .. 0,
    without = @[lackingBefore[1]]))

proc writeForeignGame(folder: string) =
  ## That for 1996/97 as the versions for other countries have it: with the players in three files,
  ## and with the names of countries in French or Italian. One field has another name there.
  const foreign = {"Germany": "Allemagne", "Italy": "ITALIA", "Scotland": "Ecosse"}.toTable
  let read = openOfficial(inventedFolder)
  folder.writeOlderGame
  let players = read(playerFile)
  let third = players.readDatabase.len div 3
  for i, part in [0 .. third - 1, third .. 2 * third - 1, 2 * third .. int.high]:
    writeFile(folder / "PLDATA" & $(i + 1) & ".DB1",
              players.toOlder(playerLayout, playerFields, part))
  let fields = managerFields.pairs.toSeq & ("Seasons", "Yrs In Game")
  writeFile(folder / "MGDATA.DB1", read(managerFile).toOlder(managerLayout, fields.toTable))
  for file in ["TMDATA", "PLDATA1", "PLDATA2", "PLDATA3", "MGDATA"]:
    let path = folder / file & ".DB1"
    var database = readFile(path).readDatabase
    for field in ["Long Name", "Short Name", "Nation", "M/Int"]:
      if not database.has(field): continue
      for row in 0 ..< database.len:
        let name = database.text(row, field)
        if name in foreign: database.write(row, field, foreign[name])
    writeFile(path, database.contents)

suite "a database for 1996/97":
  test "has all that a new game needs, with the players in two files":
    let folder = newFolder()
    folder.writeOlderGame
    check openGameFiles(folder).missingFiles.len == 0
    let read = openOfficial(folder)
    check read.findFaults({england, scotland}).len == 0
    let draft = openDraft(read)
    check (draft.guessSeason, draft.officialSeason.first) == (1996, 1996)
    check read(playerFile).readDatabase.len ==
      openOfficial(inventedFolder)(playerFile).readDatabase.len
    removeFile(folder / "PLDATA2.DB1")
    check openGameFiles(folder).missingFiles == @[playerFile]

  test "makes a game with the same clubs and managers":
    let folder = newFolder()
    folder.writeOlderGame
    let (older, usual) = (newWorld(openOfficial(folder)), newWorld(openOfficial(inventedFolder)))
    check older.findFault == ""
    for club in usual.game.clubs.items:
      if club.division.isNone: continue
      let same = older.game.clubs[older.game.findTeam(club.longName).get]
      check (same.town, same.ground, same.reputation, same.homeColors, same.division) ==
        (club.town, club.ground, club.reputation, club.homeColors, club.division)
      check same.squad.len > 0
      check same.manager.isSome == club.manager.isSome
      if club.manager.isSome:
        check older.game.managers[same.manager.get].secondName ==
          usual.game.managers[club.manager.get].secondName
    check older.game.freeTransfer.isSome and older.game.minorTeam.isSome

  test "can be from the year before, which lacks a little more":
    let folder = newFolder()
    folder.writeOldestGame
    let read = openOfficial(folder)
    let draft = openDraft(read)
    check (draft.guessSeason, draft.officialSeason.first) == (1995, 1995)
    check read.findFaults({england, scotland}).len == 0
    let world = newWorld(read)
    check world.findFault == ""
    proc developed(country: string): int =
      world.game.clubs[world.names.index(nations).findTeam(country).get].developed
    check ["England", "Czech Republic", "Angola"].mapIt(it.developed) == @[1, 2, 3]
    check world.game.players.items.toSeq.anyIt(it.reputation > 50)

  test "is the same with countries in another language, and with players in three files":
    let folders = [newFolder(), newFolder()]
    folders[0].writeOlderGame
    folders[1].writeForeignGame
    check openGameFiles(folders[1]).missingFiles.len == 0
    let drafts = folders.mapIt(openDraft(openOfficial(it)))
    check drafts[1].search(teamRecords, "Allemagne").len > 0
    for draft in drafts: check draft.mend.len == 0
    for kind in DatabaseKind:
      let (usual, foreign) = (drafts[0].files[kind], drafts[1].files[kind])
      check foreign.len == usual.len
      for field in ["UK Long Name", "UK Short Name", "Nation", "National Job", "Date of Birth"]:
        if not usual.has(field): continue
        for row in 0 ..< usual.len: check foreign.text(row, field) == usual.text(row, field)
    let experience = drafts.mapIt(it.files[managerRecords].number(0, "Yrs In Game"))
    check experience[0].isSome and experience[0] == experience[1]

  test "can be changed, and then has the players in one file":
    let (folder, library) = (newFolder(), openLibrary(newFolder()))
    folder.writeOlderGame
    let draft = openDraft(openOfficial(folder))
    check draft.usualFields(playerRecords) == @["Nation", "Club"]
    for kind in DatabaseKind:
      for field in draft.usualFields(kind) & draft.nameField(kind):
        check field in draft.files[kind].listFields
        var rows = draft.search(kind, "")
        draft.sort(kind, rows, field, fromHighest = false)
    let row = draft.add(playerRecords, "Newman")
    draft.change(playerRecords, row, "Club", draft.nameOf(teamRecords, 0))
    draft.change(managerRecords, 0, "Ability", "77")
    library.keep("Changed", draft, openOfficial(folder), usualSeason)
    let read = openOfficial(library.listDatabases[0].folder)
    let again = openDraft(read)
    check again.nameOf(playerRecords, row) == draft.nameOf(playerRecords, row)
    check again.files[managerRecords].number(0, "Judgement") == some(77)
    check read.findFaults({england}).len == 0

  test "has careers without the number of caps":
    let entries = careers.readCareers(hasCaps = false)
    check entries.len == 1
    check entries[0].name == "Player,Some"
    check entries[0].spells.mapIt((it.year, it.club, it.games, it.goals)) ==
      @[(1994, "Arsenal", 30, 5), (1995, "", 32, 6)]
