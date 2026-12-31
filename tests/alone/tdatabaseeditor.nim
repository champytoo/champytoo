## Changing the database that new games are made from.

import std/[math, options, os, sequtils, sets, strutils]
import helpers/[folders, invented_worlds, own_games, suites]
import io/[database_fields, databases, game_files]
import sim/games
import sim/teams/team_search
import ui/[database_pages, list_pages, menus, messages, page_parts]
import sim/start/entries
import world/[creation, database_drafts, game_library, game_store]

const
  edit = startTargets[editItem]
  (teams, players) = (ord(teamRecords), ord(playerRecords))
  firstRow = firstRowTarget
  potentialRow = firstRow + 21 ## of a player
  premier = "EPR"

proc openInvented(): DatabaseDraft = openDraft(openOfficial(inventedFolder))

proc rowOf(draft: DatabaseDraft; kind: DatabaseKind; name: string): int =
  ## The record with exactly this name.
  for row in draft.search(kind, name):
    if draft.nameOf(kind, row) == name: return row
  -1

proc fieldOf(name: string): int =
  ## The button of a field of the players, where one chooses what the list shows.
  let fields = openInvented().files[playerRecords].listFields.filterIt(it != "Second Name")
  firstRow + fields.find(name)

proc countEnglish(draft: DatabaseDraft): CountryCount =
  draft.countByCountry.filterIt(it.name == "England")[0]

proc play(folder: string; words: openArray[string]; clicks: openArray[int]): Clicker =
  ## Click and type all this in the program, which has its own files in a folder, and then leave it.
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks,
                         gameFolder = newFolder()).clicker

proc bring(folder: string): Library =
  ## Let the player have imported the invented database.
  result = newGameStore(folder).library
  discard result.duplicate(Collection(folder: inventedFolder), "Mine")

proc change(folder: string; words: openArray[string]; clicks: varargs[int]): Played =
  ## The same in a duplicate of the invented database, with the name that the program suggests.
  discard folder.bring
  folder.playUntilClosed(newAutosave(folder / "autosave"), @[""] & @words,
                         @[edit, firstRowButtonTarget] & @clicks, gameFolder = newFolder())

proc databaseIn(folder, name: string): string = folder / "data" / "databases" / name
  ## Where the program keeps a database.

proc changedIn(folder: string): string =
  ## Where it keeps the duplicate that the player has changed, with the name that it suggests.
  folder.databaseIn("Mine edited")

func erase(text: string): string = '\b'.repeat(text.len)
  ## What to type before something else, if this is there.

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
    check allows("Ability", "200") and not allows("Ability", "201") and not allows("Ability", "-1")
    check allows("Potential", "0") and allows("Potential", "-1")
    check allows("Pace", "20") and not allows("Pace", "21") and not allows("Pace", "fast")
    check allows("Date of Birth", "13.8.70") and not allows("Date of Birth", "31.13.70")
    check allows("Contract Ends", "6.99") and not allows("Contract Ends", "99")

suite "a draft of a database":
  test "finds records by a part of a name, in small or large letters":
    let draft = openInvented()
    let team = draft.nameOf(teamRecords, draft.files[teamRecords].len - 1)
    check draft.search(teamRecords, team).len > 0
    check draft.search(teamRecords, "ENGLAND") == draft.search(teamRecords, "england")
    check draft.search(teamRecords, "").len == draft.files[teamRecords].len

  test "finds records by anything that is written in them":
    let draft = openInvented()
    draft.change(playerRecords, 7, "Date of Birth", "13.8.70")
    check 7 in draft.search(playerRecords, "13.8.70")
    draft.change(teamRecords, 3, "Stadium Name", "The Meadow")
    check draft.search(teamRecords, "the meadow") == @[3]

  test "sorts records by one field after the other":
    let draft = openInvented()
    for row, (first, second, born, ability) in [("Bo", "Ask", "1.2.71", "90"),
                                                ("Al", "Ask", "13.8.70", "120"),
                                                ("Cy", "Åkers", "2.2.70", "120")]:
      draft.change(playerRecords, row, "First Name", first)
      draft.change(playerRecords, row, "Second Name", second)
      draft.change(playerRecords, row, "Date of Birth", born)
      draft.change(playerRecords, row, "Ability", ability)
    var rows = @[0, 1, 2]
    draft.sort(playerRecords, rows, "Second Name", fromHighest = false)
    check rows == @[1, 0, 2]
    draft.sort(playerRecords, rows, "Ability", fromHighest = true)
    check rows == @[1, 2, 0] # The two with 120 stay in the order of their names.
    draft.sort(playerRecords, rows, "Date of Birth", fromHighest = false)
    check rows == @[2, 1, 0]

  test "deletes several records, and the rest of a list stays right":
    let draft = openInvented()
    let count = draft.files[playerRecords].len
    let rows = @[9, 2, 5, 0, 7]
    let names = rows.mapIt(draft.nameOf(playerRecords, it))
    draft.delete(playerRecords, 2, 5)
    check draft.files[playerRecords].len == count - 2
    check rows.without(@[2, 5]).mapIt(draft.nameOf(playerRecords, it)) ==
      @[names[0], names[3], names[4]]

  test "lets everybody go along when a club gets another name":
    let draft = openInvented()
    let row = draft.search(teamRecords, premier)[0]
    let before = draft.nameOf(teamRecords, row)
    proc countPeople(name: string): int =
      result = 0
      for kind in [playerRecords, managerRecords]:
        for person in 0 ..< draft.files[kind].len:
          if draft.files[kind].text(person, "Current Club") == name: inc result
    let people = countPeople(before)
    draft.change(teamRecords, row, "UK Short Name", "Athletic")
    draft.change(teamRecords, row, "UK Long Name", "Athletic Club")
    check people > 0
    check (countPeople("Athletic Club"), countPeople(before)) == (people, 0)

  test "is kept beside the one that it came from, which stays as it is":
    let (draft, read) = (openInvented(), openOfficial(inventedFolder))
    let library = openLibrary(newFolder())
    let before = readFile(inventedFolder / "TMDATA.DB1")
    draft.change(teamRecords, draft.search(teamRecords, premier)[0], "Stadium Name", "The Meadow")
    library.keep("Mine", draft, read, usualSeason)
    check readFile(inventedFolder / "TMDATA.DB1") == before
    let kept = library.listDatabases
    check kept.mapIt(it.name) == @["Mine"]
    let again = openDraft(openOfficial(kept[0].folder))
    check again.files[teamRecords].text(again.search(teamRecords, premier)[0], "Stadium Name") ==
      "The Meadow"
    # What else a game needs has come along.
    for file in [careerFile, extraNamesFile, oldHallFile]:
      check openOfficial(kept[0].folder)(file) == read(file)

suite "the statistics of a database":
  test "count what a country has":
    let draft = openInvented()
    let countries = draft.countByCountry
    check countries.mapIt(it.name).toHashSet.len == countries.len
    check countries[0].players >= countries[^1].players
    check countries.mapIt(it.players).sum == draft.files[playerRecords].len
    let before = draft.countEnglish
    let elsewhere = draft.countElsewhere(playerRecords)
    let row = draft.add(playerRecords, "Newman")
    draft.change(playerRecords, row, "Nation", "England")
    let now = draft.countEnglish
    check (now.players, now.clubs, now.managers) ==
      (before.players + 1, before.clubs, before.managers)
    check draft.countElsewhere(playerRecords) == elsewhere + 1

  test "know a country by its short name too":
    let draft = openInvented()
    draft.change(teamRecords, draft.rowOf(teamRecords, "England"), "UK Short Name", "Albion")
    let before = draft.countEnglish
    let row = draft.add(playerRecords, "Newman")
    draft.files[playerRecords].write(row, "Nation", "Albion")
    check draft.countEnglish.players == before.players + 1

  test "leave out what is not known":
    check average(@[100, 0, notSet, 120]) == some(110.0)
    check average(@[0, notSet]).isNone

  test "are shown for each topic":
    let draft = openInvented()
    draft.change(playerRecords, 0, "Potential", "200")
    let folder = newFolder()
    let library = newGameStore(folder).library
    let topics = toSeq(StatisticsTopic).mapIt(firstTopicTarget + ord(it))
    library.keep("Mine", draft, openOfficial(inventedFolder), usualSeason)
    let clicker = folder.play([], @[edit, firstPickTarget, statisticsTarget] & topics &
                                  @[nextTarget, doneTarget, doneTarget, doneTarget])
    for text in ["Players at other clubs or none", "200 or more", "Heading", "England"]:
      check clicker.findPages(text).len > 0

suite "the database editor":
  test "changes a team, which a new game then has":
    let folder = newFolder()
    # The first field is the long name, and all letters of the old one go away.
    let old = openInvented()
    let row = old.search(teamRecords, premier)[0]
    let name = old.nameOf(teamRecords, row)
    discard folder.change([premier, name.erase & "Athletic Club"], teams, firstRow, firstRow,
                          doneTarget, doneTarget, doneTarget, yesTarget)
    let read = openOfficial(folder.changedIn)
    check openDraft(read).rowOf(teamRecords, "Athletic Club") >= 0
    let world = create(NewWorld(leagues: {england}, random: Random(state: 1997),
                                readOfficial: read))
    let club = world.game.findTeam("Athletic Club")
    check club.isSome and world.game.clubs[club.get].squad.len > 0

  test "changes a duplicate that the player gives a name, and not the database itself":
    let folder = newFolder()
    let library = folder.bring
    let add = @[players, cornerTarget, doneTarget, doneTarget, doneTarget, yesTarget]
    proc has(database, player: string): bool =
      openDraft(openOfficial(folder.databaseIn(database))).rowOf(playerRecords, player) >= 0
    # The same name is not possible.
    let seen = folder.play(["Mine edited".erase & "Mine", "", "", "Newman"],
                           @[edit, firstRowButtonTarget, doneTarget] & add)
    check seen.findPages("The duplicate needs another name than <Mine>.").len == 1
    check library.listDatabases.mapIt(it.name) == @["Mine", "Mine edited"]
    check has("Mine edited", "Newman") and not has("Mine", "Newman")
    # Whoever chooses the name of a database changes that one, and the list comes back.
    let clicks = @[edit, firstPickTarget] & add & @[firstPickTarget + 1] & add & @[doneTarget]
    let next = folder.play(["", "Ownman", "", "Oldman"], clicks)
    check next.findPages("Duplicate Database").len == 0
    check next.findPages("Choose a Database").len == 3
    check has("Mine", "Ownman") and not has("Mine edited", "Ownman")
    check has("Mine edited", "Oldman") and has("Mine edited", "Newman")
    # The next duplicate gets another name.
    discard folder.play([""], [edit, firstRowButtonTarget, doneTarget])
    check library.listDatabases.mapIt(it.name) == @["Mine", "Mine edited", "Mine edited 2"]

  test "only lists databases that the player has imported":
    let folder = newFolder()
    proc open(clicks: varargs[int]): Clicker =
      folder.playUntilClosed(newAutosave(folder / "autosave"), [], @[edit] & @clicks,
                             gameFolder = inventedFolder).clicker
    let without = open()
    check without.findPages("There is no database yet.").len == 1
    check without.findPages("Choose a Database").len == 0
    discard folder.bring
    let one = open(doneTarget)
    check one.findPages("Choose a Database").len == 1 and one.findPages("Mine").len == 1
    check one.findPages(inventedFolder.lastPathPart).len == 0

  test "keeps no changes if the player does not want that":
    let folder = newFolder()
    discard folder.change(["", "Nobody"], players, cornerTarget, doneTarget, doneTarget,
                          doneTarget, noTarget, yesTarget)
    for file in databaseFiles:
      check openOfficial(folder.changedIn)(file) == openOfficial(inventedFolder)(file)

  test "goes back to the list if the player gives the duplicate no name":
    let folder = newFolder()
    let library = folder.bring
    let seen = folder.play(["\e"], @[edit, firstRowButtonTarget, doneTarget])
    check seen.findPages("Choose a Database").len == 2
    check library.listDatabases.len == 1

  test "adds a player and deletes one":
    let folder = newFolder()
    let first = openInvented().nameOf(playerRecords, 0)
    discard folder.change(["", "Newman"], players, cornerTarget, doneTarget, firstRow,
                          cornerTarget, yesTarget, doneTarget, doneTarget, yesTarget)
    let draft = openDraft(openOfficial(folder.changedIn))
    check draft.rowOf(playerRecords, "Newman") == draft.files[playerRecords].len - 1
    check draft.nameOf(playerRecords, 0) != first

  test "sorts a list by a column, and changes a value there":
    let folder = newFolder()
    var best = openInvented()
    var rows = best.search(playerRecords, "")
    best.sort(playerRecords, rows, "Ability", fromHighest = true)
    # Instead of the club, the list shows the ability, behind the country.
    discard folder.change(["", "\b\b\b77"], players, fieldsTarget,
                          fieldOf("Current Club"), fieldOf("Ability"), doneTarget, firstHeadTarget +
                              2, valueTarget(1, 1), doneTarget, doneTarget, yesTarget)
    let draft = openDraft(openOfficial(folder.changedIn))
    check draft.files[playerRecords].number(rows[1], "Ability") == some(77)
    check draft.files[playerRecords].number(rows[0], "Ability") ==
      best.files[playerRecords].number(rows[0], "Ability")

  test "deletes the records between two numbers of a list, if the player is sure":
    let folder = newFolder()
    let before = openInvented()
    let played = folder.change(["", "3-2", "3-5"], players, deleteTarget, doneTarget,
                               deleteTarget, yesTarget, doneTarget, doneTarget, yesTarget)
    check played.clicker.findPages("The list has the numbers from 1 to").len == 1
    let draft = openDraft(openOfficial(folder.changedIn))
    check draft.files[playerRecords].len == before.files[playerRecords].len - 3
    check draft.nameOf(playerRecords, 1) == before.nameOf(playerRecords, 1)
    check draft.nameOf(playerRecords, 2) == before.nameOf(playerRecords, 5)

  test "says what cannot be in a field, and asks again":
    let folder = newFolder()
    let played = folder.change(["", "\b\b\b900", "\b\b\b120"], players, firstRow,
                               potentialRow, doneTarget, doneTarget, doneTarget, doneTarget,
                               yesTarget)
    check played.clicker.findPages("<900> cannot be here.").len == 1

  test "tells what numbers mean that stand for something else":
    let draft = openInvented()
    for (field, text) in [("Ability", "0"), ("Potential", "-1"), ("Defence", "2")]:
      draft.change(playerRecords, 0, field, text)
    let folder = newFolder()
    let library = newGameStore(folder).library
    library.keep("Mine", draft, openOfficial(inventedFolder), usualSeason)
    let clicker = folder.play(["", "\e"], [edit, firstPickTarget, players, firstRow, potentialRow,
                                         doneTarget, doneTarget, doneTarget, doneTarget])
    for text in ["0: unknown", "-1: great talent", "2: best there"]:
      check clicker.findPages(text).len > 0
    check clicker.findPages("-1 stands for a great talent.").len == 1
