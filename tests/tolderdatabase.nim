## Games from the databases of the versions for 1995/96 and 1996/97, whose files are a little
## different.
##
## Needs nothing of the original.

import std/[options, os, sequtils, strutils, tables]
import io/[databases, game_files, official_files, official_texts]
import sim/games except Table
import sim/random
import sim/teams/team_names
import world/[creation, database_drafts, new_people, soundness, worlds]
import invented/[database_file, database_layouts]
import folders, invented_files, suites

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
    let isNumber = entry[0] == database_layouts.number
    var name = if isNumber: entry[1 .. ^1] else: entry
    for before, now in names:
      if now == name: name = before
    older.add (if isNumber: $database_layouts.number else: "") & name
  var records: seq[seq[Field]]
  for row in 0 ..< database.len:
    if layout == teamLayout and
        ["Under 21", "B team ?"].anyIt(database.number(row, it) != some(0)): continue
    var record: seq[Field]
    for entry in older:
      let name = entry.strip(trailing = false, chars = {database_layouts.number})
      let now = names.getOrDefault(name, name)
      if entry[0] == database_layouts.number:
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

proc newWorld(read: ReadOfficial): World =
  create(NewWorld(leagues: {england}, random: Random(state: 1997), readOfficial: read))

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

suite "a database for 1996/97":
  test "has all that a new game needs, with the players in two files":
    let folder = newFolder()
    folder.writeOlderGame
    check openGameFiles(folder).missingFiles.len == 0
    let read = openOfficial(folder)
    check read.findFaults({england, scotland}).len == 0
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
    check read.findFaults({england, scotland}).len == 0
    let world = newWorld(read)
    check world.findFault == ""
    proc developed(country: string): int =
      world.game.clubs[world.names.index(nations).findTeam(country).get].developed
    check ["England", "Czech Republic", "Angola"].mapIt(it.developed) == @[1, 2, 3]
    check world.game.players.items.toSeq.anyIt(it.reputation > 50)

  test "can be changed, and then has the players in one file":
    let (folder, changed) = (newFolder(), newFolder() / "database")
    folder.writeOlderGame
    let draft = openDraft(openOfficial(folder))
    let row = draft.add(playerRecords, "Newman")
    draft.change(playerRecords, row, "Club", draft.describe(teamRecords, 0).name)
    draft.change(managerRecords, 0, "Ability", "77")
    draft.save(changed, folder)
    let again = openDraft(openOfficial(changed))
    check again.describe(playerRecords, row) == draft.describe(playerRecords, row)
    check again.files[managerRecords].number(0, "Judgement") == some(77)
    check openOfficial(changed).findFaults({england}).len == 0

  test "has careers without the number of caps":
    let entries = careers.readCareers(hasCaps = false)
    check entries.len == 1
    check entries[0].name == "Player,Some"
    check entries[0].spells.mapIt((it.year, it.club, it.games, it.goals)) ==
      @[(1994, "Arsenal", 30, 5), (1995, "", 32, 6)]
