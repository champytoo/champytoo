## How saved games are written: values with names, games of earlier versions of ChampyToo, and files
## that somebody has made up.

import std/[options, os, random, sequtils, strutils]
import helpers/[invented_worlds, own_games, saved_names, suites]
import io/[bytes, sealed_files, stored_values]
import sim/[calendar, games, lists]
import sim/players/careers
import ui/[menus, messages, page_parts]
import world/[game_store, soundness]
from helpers/folders import newFolder

# --- Values ---
# How values are written, and found again by their names.

type
  Foot = enum left, right
  LaterFoot = enum both, right, left
  Boot = object
    size: int
    foot: Foot
    owner: Option[string]
    colors: seq[string]
    price: float
  LaterBoot = object
    price: float
    studs: int
    foot: LaterFoot
    size: int
    marks: array[LaterFoot, int]
  SizedInWords = object
    size: string
  Kit = object
    boots: array[Foot, Boot]
    numbers: array[2 .. 4, int]
    feet: set[Foot]
  Shelf = object
    boots: seq[Boot]
    label: string
  FullShelf = object ## the same with less room for each boot
    boots: seq[Stored[Boot]]
    label: string

const boot = Boot(size: -43, foot: right, owner: some("Bergkamp"), colors: @["red", "", "white"],
                  price: 59.95)

func reread[T](value: auto; start: T): T =
  result = start
  readStored(toStored(value), result)

suite "values in a file":
  test "come back as they were":
    let kit = Kit(boots: [boot, Boot(size: high(int) div 4)], numbers: [7, -1, 300], feet: {right})
    check reread(kit, Kit()) == kit
    for size in [high(int) div 2, high(int) div 2 - 1, -(high(int) div 2) - 1, 127 shl 55]:
      check reread(Boot(size: size), Boot()).size == size
  test "are found by their names":
    let later = reread(boot, LaterBoot(studs: 6))
    check later == LaterBoot(price: 59.95, studs: 6, foot: LaterFoot.right, size: -43)
  test "have to be of the right kind":
    expect StoredError: discard reread(boot, SizedInWords())
  test "can be kept as bytes, which makes no difference in the file":
    let long = Boot(size: 7, colors: @["red".repeat(1000)]) # others get this one without a copy
    let shelf = Shelf(boots: @[boot, long, boot], label: "old")
    let full = FullShelf(boots: shelf.boots.mapIt(it.inBytes), label: "old")
    check full.boots.mapIt(it.value) == shelf.boots
    check toStored(full) == toStored(shelf)
    check reread(full, Shelf()) == shelf
    check reread(shelf, FullShelf()) == full
    for size in [1, 100, 1_000_000]:
      check toSeq(full.toPieces.inParts(size)).join == toStored(shelf)
  test "can be kept one after the other, and copies share the first ones":
    let long = Boot(size: 7, colors: @["red".repeat(1000)])
    var all: seq[Boot]
    var row, copy: StoredRow[Boot]
    for number in 1 .. 100: # more than one piece has
      if number == 90: copy = row
      all.add (if number mod 2 == 0: boot else: long)
      row.add all[^1]
    check toSeq(row.items) == all and toSeq(copy.items) == all[0 ..< 89]
    check toStored(row) == toStored(all) and toStored(copy) == toStored(all[0 ..< 89])
    check reread(all, StoredRow[Boot]()) == row and reread(row, newSeq[Boot]()) == all
  test "take less room if they repeat themselves":
    let song = "one-nil to the Arsenal, ".repeat(1000)
    check pack(song).len < song.len div 100
    for text in ["", "a", song, song & "x", "\0".repeat(50)]: check unpack(pack(text)) == text
    expect StoredError: discard unpack(pack(song)[0 .. ^9])

# --- Earlier versions ---
# Every saved game of a release can be opened by all later ones.

const
  lost = """

These lines of tests/saves/names.txt are in saved games of players, but nothing has these names
now, or it is of another kind:

$1

- If you have renamed something, put its former and its present name into `formerNames` in
  src/io/stored_values.nim. Then it is found again.
- If it is of another kind now, give it another name too, as older games could not be read.
- If nobody needs it any more, delete these lines."""
  unknown = """

These names are new in saved games. If they are meant to stay, note them in
tests/saves/names.txt with `tools/bin/nim c -r tests/record/keep_saves.nim`:

$1"""
  slot = 1
  savedOn = Date(year: 1997, month: 8, day: 1) ## the day in `tests/record/keep_saves.nim`

type
  FormerMood = enum calm, whim
  Mood = enum calm, angry, personality
  FormerPlayer = object
    whim: int
    mood: FormerMood
  LaterPlayer = object
    mood: Mood
    personality: int

func list(lines: seq[string]): string = lines.join("\n")

suite "saved games of earlier versions":
  test "have no name that the program does not know any more":
    let (gone, new) = (findGone(), findNew())
    if gone.len > 0: checkpoint lost % gone.list
    check gone.len == 0
    if new.len > 0: checkpoint unknown % new.list
    check new.len == 0

  test "have former names that lead to those of now":
    var player = LaterPlayer()
    readStored(toStored(FormerPlayer(whim: 7, mood: whim)), player)
    check player == LaterPlayer(personality: 7, mood: personality)

  test "open with all that they had: version 0.9":
    let path = savesFolder / "0.9.save"
    let title = path.readStart(200).readTitle
    check title.name == "A game of 0.9"
    let world = restore(path)
    check title.date == world.game.today and world.game.today == some(savedOn)
    let club = world.game.clubs[ClubId(5)]
    check club.longName == "Leicester" # a real name that the invented game has for one rule
    check club.cash.toInt == 3_866_384
    check (club.squadSize, club.personality) == (25, 205)
    check world.game.managers[club.manager.get].secondName == "Lovelace"
    let player = world.game.players[PlayerId(9)]
    check player.secondName == "Dromonix"
    check (player.born, player.wage) == (Date(year: 1968, month: 1, day: 6), 30_000.0)
    check (player.clubAdaptation, player.nationalAdaptation) == (227, 145)
    check player.attributes[aggression .. creativity] == [10, 6, 16, 9, 5]
    check world.playerAnnals[PlayerId(9)].career[0].record.goals == 7
    check world.reports[0].names[homeSide][1].secondName == "Ustitch"
    check (world.reports.len, world.transfers.len, world.deals.len) == (68, 68, 18)

  test "go on from where they were":
    let folder = newFolder()
    copyFile(savesFolder / "0.9.save", folder.saveOf(slot))
    let played = folder.playLeading([], [startTargets[restoreItem], slot],
      proc (clicker: Clicker; world: World): bool =
        clicker.isAtMenu and world.game.today.get > savedOn.dayAfter.dayAfter,
      gameFolder = inventedFolder)
    check played.wasClosed
    check played.world.findFault == ""

# --- Made up files ---
# A file can have a checksum that fits and still make no sense. It is refused then, and never ends
# the program.

const
  signature = "ChampyToo saved game\n"
  present = 2 ## the version of saved games
  damaged = "This saved game is damaged."
  (rounds, mostChanges, mostZeros) = (20, 20, 300_000_000)

type
  Crumb = object
    size: int
  Slice = object
    size: range[0 .. 3]
  Loaf = object
    size: int
    crumbs: array[1 shl 16, int]

func nest(depth: int): string = (char(ord(row)) & "\0\1").repeat(depth)
  ## The beginning of rows within rows.

func sealed(title, values: string; version = present): string =
  var contents = title.withLength
  if version == present: contents.putCount values.len
  contents.add(if version == present: pack(values).withLength else: pack(values))
  seal(contents, signature, version)

func takeApart(savedGame: string): tuple[title, values: string] =
  var contents = Cursor(data: savedGame.openSeal(signature, present))
  result.title = contents.takePart
  result.values = contents.takeUnpacked(contents.takeCount)

proc refusal(savedGame: string): string =
  ## What a player hears about a file, or "" if it can be opened.
  try: discard readSavedGame(savedGame)
  except SavedGameError as error: return error.msg
  ""

proc isRefused[T](data: string; kind: typedesc[T]): bool =
  ## Is it no value of this type?
  var value = default(T)
  try: readStored(data, value)
  except StoredError: return true
  false

suite "a file that somebody has made up":
  let world = newInventedWorld()
  let (title, values) = world.toSavedGame("My game").takeApart

  test "can be a good one, also of the first version, which packed all at once":
    for version in 1 .. present: check sealed(title, values, version).refusal == ""

  test "is refused or opened, whatever was changed in it":
    var luck = initRand(1997)
    for _ in 1 .. rounds:
      var changed = values
      for _ in 1 .. luck.rand(1 .. mostChanges):
        changed[luck.rand(changed.high)] = char(luck.rand(255))
      check sealed(title, changed).refusal in ["", damaged]

  test "is refused if something in it leads nowhere":
    let world = newInventedWorld()
    world.game.players[PlayerId(0)].club = some(ClubId(-1))
    check world.toSavedGame("My game").refusal == damaged

  test "is refused if its values are of another kind than they say":
    check toStored(Crumb(size: 4)).isRefused(Slice)
    check not toStored(Crumb(size: 3)).isRefused(Slice)
    for kind in [maybe, row, group]: check (char(ord(kind)) & "\0\0").isRefused(Crumb)
    check nest(100_000).isRefused(seq[Crumb])

  test "is refused if it needs more memory than any computer has":
    let crumbs = toStored(newSeq[Crumb](10_000))
    check crumbs.isRefused(seq[Loaf])
    check crumbs.isRefused(seq[Stored[Loaf]]) and crumbs.isRefused(StoredRow[Loaf])
    expect StoredError: discard unpack(pack("\0".repeat(mostZeros)))
    var parts = Cursor(data: pack("").withLength)
    expect StoredError: discard parts.takeUnpacked(high(int))

  test "is still shown, so that it can be deleted":
    let folder = newFolder()
    for file in [folder.saveOf(slot), folder / "autosave"]:
      writeFile(file, sealed(nest(100_000), nest(100_000)))
    let played = folder.playUntilClosed(newAutosave(folder / "autosave"), [],
      [startTargets[restoreItem], doneTarget, startTargets[deleteItem], yesTarget, doneTarget],
      leaves = false, gameFolder = inventedFolder)
    check played.clicker.findPages(damaged).len == 1
    check not fileExists(folder.saveOf(slot))

  test "is shown by its name if only the rest of it is damaged":
    let folder = newFolder()
    let store = newGameStore(folder)
    writeFile(folder.saveOf(slot), sealed(title, values)[0 ..< 1000])
    store.open
    check store.nameOf(slot) == "My game"
    check store.dateOf(slot) == world.game.today
    expect SavedGameError: discard store.restore(slot)
