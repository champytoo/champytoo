## Read a game that the original has saved, and compare it with the game that is in its memory and
## with the databases.

import std/[options, os, sequtils, sugar, tables, unittest]
import host/[computer, disk, guest_memory, layout, live_game]
import io/[databases, saved_games]
import sim/games
import player, states

const
  slot = 1
  saveControl = 0
  optionsControl = 6
  seasonAt = 0xA44975'u32.listed

type Pair[T] = tuple[item: T, row: int] ## somebody, and where the database has them

proc save(somebody: player.Player): SlotContents =
  ## Save from the main menu, and return the slot's files.
  somebody.press(optionsControl)
  somebody.press(saveControl)
  for file, data in result.mpairs: data = somebody.computer.disk.readWritten(file.fileName(slot))

proc openDatabase(name: string): Database =
  readDatabase(readFile(newDisk(gameFolder, newFolder()).findPath(name).get))

func fullName(person: players.Player | Manager): string = person.firstName & "/" & person.secondName

func sourceName(source: Database; row: int): string =
  source.text(row, "First Name") & "/" & source.text(row, "Second Name")

proc findPairs[T](items: seq[(string, T)]; source: Database;
                  name: (Database, int) -> string): seq[Pair[T]] =
  ## All whose name nobody shares, here or there.
  var rows: Table[string, seq[int]]
  for row in 0 ..< source.len: rows.mgetOrPut(source.name(row)).add row
  let uses = items.mapIt(it[0]).toCountTable
  for (key, item) in items:
    if uses[key] == 1 and rows.getOrDefault(key).len == 1: result.add (item, rows[key][0])

proc compareField(source: Database; field: string; least: float;
                  values: seq[tuple[row, inGame: int]]) =
  ## The database has to agree in at least this share of the values, of those for which it says
  ## something: the original chooses a number for a 0.
  var equal, total = 0
  for (row, inGame) in values:
    let wanted = source.number(row, field).get(0)
    if wanted == 0: continue
    inc total
    if inGame == wanted: inc equal
  checkpoint(field & ": " & $equal & " of " & $total & " as in the database")
  check total > 0 and equal.float >= least * total.float

template checkField(pairs, source, field, least, value: untyped) =
  ## Compare the `value` of each `it` with what the database has.
  var values: seq[tuple[row, inGame: int]]
  for (item, row) in pairs:
    let it {.inject.} = item
    values.add (row, int(value))
  source.compareField(field, least, values)

suite "a saved game":
  let original = restore(mainMenu)
  original.computer.memory.write(seasonAt, 95'u8) # another number is the same as the real one
  let files = original.save
  let game = readSavedGame(files)

  test "is written again in the same bytes":
    let again = game.toFiles
    for file, data in files:
      checkpoint($file)
      let isSame = again[file] == data
      check isSame

  test "is the game in the original's memory":
    let live = readGame(original.computer.memory)
    let areSame = [game.players == live.players, game.clubs == live.clubs,
                   game.managers == live.managers, game.competitions == live.competitions,
                   game.humans == live.humans, game.clubsByName == live.clubsByName]
    check areSame == [true, true, true, true, true, true]
    check (game.today, game.lastTurn) == (live.today, live.lastTurn)
    check (game.weekday, game.season, game.seasonsBegun) ==
          (live.weekday, live.season, live.seasonsBegun)

  test "has names with their nations":
    let bergkamp = game.names.filterIt(it.text == "Bergkamp" and it.kind == secondName)
    check bergkamp.len == 1
    check game.clubs[bergkamp[0].nation.get].shortName == "Holland"

  test "remembers what was changed, and nothing else changes":
    var changed = game
    let id = toSeq(game.players.ids).filterIt(game.players[it].secondName == "Bergkamp")[0]
    template player: untyped = changed.players[id]
    player.club = none(ClubId)
    player.firstName = "Dénis"
    player.positions[support] = 2
    player.contractEnds = some(Date(year: 1999, month: 2, day: 1))
    changed.today = some(Date(year: 1998, month: 1, day: 2))
    changed.names[5].text = "Fennel"
    let again = readSavedGame(changed.toFiles)
    check again.players[id] == changed.players[id]
    check again.today == changed.today
    let areSame = [again.players == changed.players, again.names == changed.names,
                   again.clubs == game.clubs, again.players == game.players]
    check areSame == [true, true, true, false]

  test "is refused if a file is not whole":
    for change in [(data: string) => data[0 .. ^2], (data: string) => data & "!"]:
      var broken = files
      broken[managersFile] = change(broken[managersFile])
      expect CatchableError: discard readSavedGame(broken)

suite "the databases":
  let game = readSavedGame(restore(mainMenu).save)

  test "have the players that a new game begins with":
    let source = openDatabase("players.db1")
    let pairs = findPairs(game.players.items.mapIt((it.fullName, it)), source, sourceName)
    pairs.checkField(source, "Reputation", 0.99, it.reputation)
    # The original changes most numbers a little for some players when a game begins.
    pairs.checkField(source, "Ability", 0.5, it.ability)
    pairs.checkField(source, "Potential", 0.5, it.potential)
    pairs.checkField(source, "Caps", 0.5, it.caps)
    pairs.checkField(source, "Goals", 0.5, it.goals)
    for (position, field) in {goalkeeper: "Goalkeeper", sweeper: "Sweeper", defender: "Defence",
                              anchor: "Anchor", midfielder: "Midfield", support: "Support",
                              attacker: "Attack"}:
      pairs.checkField(source, field, 0.5, it.positions[position])
    for (side, field) in {rightSide: "Right Sided", leftSide: "Left Sided", center: "Central"}:
      pairs.checkField(source, field, 0.5, it.sides[side])

  test "have the attributes of the players":
    const fields: array[Attribute, string] = ["Aggression", "Big-Occasion", "Character",
      "Consistency", "Creativity", "Determination", "Dirtyness", "Dribbling", "Flair", "Heading",
      "Influence", "Inj Prone", "Adaptability", "Off the ball", "Pace", "Passing", "Positioning",
      "Set Pieces", "Shooting", "Stamina", "Strength", "Tackling", "Technique"]
    let source = openDatabase("players.db1")
    let pairs = findPairs(game.players.items.mapIt((it.fullName, it)), source, sourceName)
    for attribute, field in fields:
      let least = if attribute in {consistency, technique}: 0.99 else: 0.5
      pairs.checkField(source, field, least, it.attributes[attribute])

  test "have the clubs":
    let source = openDatabase("tmdata.db1")
    let pairs = findPairs(game.clubs.items.mapIt((it.longName, it)), source,
                          (source, row) => source.text(row, "UK Long Name"))
    pairs.checkField(source, "Reputation", 0.99, it.reputation)
    pairs.checkField(source, "League Std", 0.99, it.leagueStandard)
    pairs.checkField(source, "Blend", 0.99, it.blend)
    pairs.checkField(source, "Transfer Record", 0.99, int(it.transferRecord))
    pairs.checkField(source, "X Co-ord", 0.99, it.x)
    pairs.checkField(source, "Y Co-ord", 0.99, it.y)
    pairs.checkField(source, "Capacity", 0.99, it.capacity)
    pairs.checkField(source, "Seating", 0.99, it.seats)
    pairs.checkField(source, "Following", 0.5, it.following)

  test "have the managers":
    let source = openDatabase("mgdata.db1")
    let pairs = findPairs(game.managers.items.mapIt((it.fullName, it)), source, sourceName)
    pairs.checkField(source, "Reputation", 0.99, it.reputation)
    pairs.checkField(source, "Yrs In Game", 0.99, it.yearsInGame)
    pairs.checkField(source, "Motivating Abil", 0.99, it.motivation)
    pairs.checkField(source, "Judgement", 0.99, it.judgement)
