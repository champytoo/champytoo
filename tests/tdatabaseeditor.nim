## Changing the database that new games are made from.
##
## Needs nothing of the original.

import std/[options, os, sequtils, strutils]
import helpers/[folders, invented_worlds, own_games, suites]
import io/[database_fields, databases, game_files]
import sim/games
import sim/teams/team_kinds
import ui/[database_pages, menus, page_parts]
import world/[creation, database_drafts]

const
  edit = startTargets[editItem]
  (teams, players) = (ord(teamRecords), ord(playerRecords))
  firstRow = firstRowTarget
  (yes, no) = (1, 0)

proc openInvented(): DatabaseDraft = openDraft(openOfficial(inventedFolder))

proc rowOf(draft: DatabaseDraft; kind: DatabaseKind; name: string): int =
  ## The record with exactly this name.
  for row in draft.search(kind, name):
    if draft.describe(kind, row).name == name: return row
  -1

proc change(folder: string; words: openArray[string]; clicks: varargs[int]): Played =
  ## Click and type all this in the program, which has its own files in a folder, and then leave it.
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks,
                         gameFolder = inventedFolder)

suite "the records of a database":
  test "stay as they are when nothing is changed":
    for file in [teamFile, playerFile, managerFile]:
      let data = openOfficial(inventedFolder)(file)
      check data.readDatabase.contents == data

  test "can be changed, added and deleted":
    var database = openOfficial(inventedFolder)(playerFile).readDatabase
    let count = database.len
    let (first, last) = (database.text(0, "Second Name"), database.text(count - 1, "Second Name"))
    let row = database.add
    database.write(row, "Second Name", "Müller")
    database.write(row, "Ability", some(150))
    database.write(row, "Potential", none(int))
    database.delete(1)
    let again = database.contents.readDatabase
    check (again.len, again.text(0, "Second Name")) == (count, first)
    check again.text(count - 2, "Second Name") == last
    check again.text(count - 1, "Second Name") == "Müller"
    check (again.number(count - 1, "Ability"), again.number(count - 1, "Potential")) ==
      (some(150), none(int))
    let ids = toSeq(0 ..< again.len).mapIt(again.number(it, uniqueNumber))
    check ids.deduplicate.len == ids.len

  test "can be more than the count in the file can say":
    const mostCounted = 32_767
    let players = openOfficial(inventedFolder)(playerFile)
    var database = players.repeatRecords(mostCounted + 2).readDatabase
    check database.len == mostCounted + 2
    database.write(database.add, "Second Name", "Müller")
    check database.contents.readDatabase.text(mostCounted + 2, "Second Name") == "Müller"
    for expected in countdown(mostCounted + 2, mostCounted - 1):
      database.delete(0)
      check database.contents.readDatabase.len == expected

  test "only take what a field can have":
    let database = openOfficial(inventedFolder)(playerFile).readDatabase
    proc allows(field, text: string): bool = database.ruleOf(playerRecords, field).isValid(text)
    check allows("Ability", "200") and allows("Ability", "-1") and not allows("Ability", "201")
    check allows("Pace", "20") and not allows("Pace", "21") and not allows("Pace", "fast")
    check allows("Date of Birth", "13.8.70") and not allows("Date of Birth", "31.13.70")
    check allows("Contract Ends", "6.99") and not allows("Contract Ends", "99")

suite "a draft of a database":
  test "finds records by a part of a name, in small or large letters":
    let draft = openInvented()
    let team = draft.describe(teamRecords, draft.files[teamRecords].len - 1)
    check draft.search(teamRecords, team.name).len > 0
    check draft.search(teamRecords, "ENGLAND") == draft.search(teamRecords, "england")
    check draft.search(teamRecords, "").len == draft.files[teamRecords].len

  test "lets everybody go along when a club gets another name":
    let draft = openInvented()
    let row = draft.search(teamRecords, "EPR")[0]
    let before = draft.describe(teamRecords, row).name
    proc countPeople(name: string): int =
      result = 0
      for kind in [playerRecords, managerRecords]:
        for person in 0 ..< draft.files[kind].len:
          if draft.describe(kind, person).club == name: inc result
    let people = countPeople(before)
    draft.change(teamRecords, row, "UK Short Name", "Athletic")
    draft.change(teamRecords, row, "UK Long Name", "Athletic Club")
    check people > 0
    check (countPeople("Athletic Club"), countPeople(before)) == (people, 0)

  test "is saved beside the files that it came from, which stay as they are":
    let (draft, folder) = (openInvented(), newFolder() / "database")
    let before = readFile(inventedFolder / "TMDATA.DB1")
    draft.change(teamRecords, draft.search(teamRecords, "EPR")[0], "Stadium Name", "The Meadow")
    draft.save(folder, inventedFolder)
    check readFile(inventedFolder / "TMDATA.DB1") == before
    let again = openDraft(openOfficial(folder))
    check again.files[teamRecords].text(again.search(teamRecords, "EPR")[0], "Stadium Name") ==
      "The Meadow"
    # What else a game needs is still found.
    let others = openGameFiles(inventedFolder)
    for file in walkFiles(inventedFolder / "*"):
      check openGameFiles(folder).findPath(file.extractFilename).isSome ==
        others.findPath(file.extractFilename).isSome
    again.save(folder, folder)
    check readFile(folder / otherFolderFile) == inventedFolder

suite "the database editor":
  test "changes a team, which a new game then has":
    let folder = newFolder()
    # The first field is the long name, and all letters of the old one go away.
    let old = openInvented()
    let row = old.search(teamRecords, "EPR")[0]
    let name = old.describe(teamRecords, row).name
    discard folder.change(["EPR", '\b'.repeat(name.len) & "Athletic Club"], edit, teams, firstRow,
                        firstRow, doneTarget, doneTarget, doneTarget, yes)
    let read = openOfficial(folder / "database")
    check openDraft(read).rowOf(teamRecords, "Athletic Club") >= 0
    let world = create(NewWorld(leagues: {england}, random: Random(state: 1997),
                                readOfficial: read))
    let club = world.game.findTeam("Athletic Club")
    check club.isSome and world.game.clubs[club.get].squad.len > 0

  test "keeps nothing if the player does not want that":
    let folder = newFolder()
    discard folder.change(["", "Nobody"], edit, players, cornerTarget, doneTarget, doneTarget,
                        doneTarget, no)
    check not dirExists(folder / "database")

  test "adds a player and deletes one":
    let folder = newFolder()
    let first = openInvented().describe(playerRecords, 0).name
    discard folder.change(["", "Newman"], edit, players, cornerTarget, doneTarget, firstRow,
                        cornerTarget, yes, doneTarget, doneTarget, yes)
    let draft = openDraft(openOfficial(folder / "database"))
    check draft.rowOf(playerRecords, "Newman") == draft.files[playerRecords].len - 1
    check draft.describe(playerRecords, 0).name != first

  test "says what cannot be in a field, and asks again":
    let folder = newFolder()
    let played = folder.change(["", "\b\b\b900", "\b\b\b120"], edit, players, firstRow,
                             firstRow + 22 - 1, doneTarget, doneTarget, doneTarget, doneTarget, yes)
    check played.clicker.findPages("<900> cannot be here.").len == 1
