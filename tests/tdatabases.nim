## Games from other databases than the official one: with more teams, with other names for
## countries, and with mistakes, which the player is told before a game begins.
##
## Needs nothing of the original.

import std/[options, sequtils, strutils]
import io/[databases, game_files]
import play/days/[everybody, football_year]
import sim/[games, name_book, random, teams]
import sim/start/team_intake
import ui/[database_pages, lettering, menus, page_parts]
import world/[creation, new_people, soundness, worlds]
import invented/[made_up_names, made_up_teams]
import invented_files, own_games, quiet_display, suites
from std/os import `/`, copyFile, extractFilename, walkDir
from folders import newFolder

const
  (teamFile, playerFile, managerFile) = ("tmdata.db1", "players.db1", "mgdata.db1")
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

proc begin(files: ReadOfficial): World =
  ## A game of some days with the leagues of England.
  check files.findFaults({england}).len == 0
  result = create(NewWorld(leagues: {england}, random: Random(state: 1997), readOfficial: files))
  let year = result.newPeople(newQuietDisplay(readGameFonts().measure)).newWorldYear
  year.goOnAfterStart(isSavedGame = false)
  while result.game.daysPlayed < days:
    try: year.playStep
    except UnfinishedStep: year.goOn(year.nextStep.get)
  check result.findFault == ""

suite "games from other databases":
  test "have all teams, however many there are":
    let world = withTeams(proc (teams: var TeamList) =
      for i in 1 .. originalLimit:
        teams.clubs.add Team(name: "Extra " & $i, shortName: "Extra " & $i, home: "Peru",
                             town: "Lima", ground: "Field", level: 1)).begin
    check world.game.clubs.len > originalLimit

  test "find countries by their other names":
    let world = withTeams(proc (teams: var TeamList) =
      teams.rename("Holland", "Netherlands")).begin
    let nation = world.game.leagues[netherlands].nations[0]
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
    let folder = newFolder()
    for _, path in walkDir(inventedFolder): copyFile(path, folder / path.extractFilename)
    writeFile(folder / "PLAYERS.DB1", "no database")
    let clicks = @[startTargets[newGameItem], 0, doneTarget, doneTarget, doneTarget]
    let game = newFolder().playUntilClosed(newAutosave(folder / "autosave"), [], clicks,
                                           leaves = false, gameFolder = folder, skipsNews = false)
    check game.clicker.findPages("PLAYERS.DB1 cannot be read").len > 0
