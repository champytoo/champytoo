## The port's own saved games: nothing gets lost, later versions can open them, and a file that
## is no whole saved game is refused in plain words.
##
## Needs nothing of the original.

import std/[options, os, strutils]
import io/[counts, packing, sealed_files, stored_values]
import sim/lists
import differences, invented_files, suites
import world/[creation, saved_games, worlds]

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

const boot = Boot(size: -43, foot: right, owner: some("Bergkamp"), colors: @["red", "", "white"],
                  price: 59.95)

func reread[T](value: auto; start: T): T =
  result = start
  readStored(toStored(value), result)

proc refusal(data: string): string =
  ## What a player hears about a file.
  try: discard readSavedGame(data)
  except SavedGameError as error: return error.msg
  ""

proc newGame(): World =
  create(NewWorld(leagues: {england}, random: Random(state: 7),
                  readOfficial: openOfficial(inventedFolder)))

func findOtherNumbers(one, other: NameBook): seq[SharedName] =
  ## The names that are in another place, or not to be found at all.
  result = @[]
  for name in one.names:
    if one.numberOf(name.text, name.holder, name.owner) !=
        other.numberOf(name.text, name.holder, name.owner):
      result.add name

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
  test "take less room if they repeat themselves":
    let song = "one-nil to the Arsenal, ".repeat(1000)
    check pack(song).len < song.len div 100
    for text in ["", "a", song, song & "x", "\0".repeat(50)]: check unpack(pack(text)) == text
    expect StoredError: discard unpack(pack(song)[0 .. ^9])
  test "can still be packed as they once were":
    const steps = "\12" & "\3one" & "\6\3" & "\3two" # as many bytes in all, new, the same, back
    check unpackSteps(steps) == "oneoneonetwo"
    for wrong in ["\12\3one\6\4\3two", "\13\3one\6\3\3two", "\12\3one"]:
      expect StoredError: discard unpackSteps(wrong)

suite "a saved game of the port":
  let world = newGame()
  world.desks.add Desk(applications: @[ClubId(4)])
  let saved = world.toSavedGame("My game")

  test "is the same game again":
    check findDifference(world, readSavedGame(saved)) == ""
  test "can be from before the way of packing changed":
    let data = toStored(world[])
    var contents: string
    for part in [toStored(SaveTitle(name: "Old")), data]: # the world as a single step of new bytes
      contents.putCount part.len
      if part == data: contents.putCount part.len
      contents.add part
    let old = seal(contents, saved[0 .. saved.find('\n')], version = 1)
    check readTitle(old).name == "Old"
    check findDifference(world, readSavedGame(old)) == ""
  test "finds everybody's names":
    check findOtherNumbers(world.names, readSavedGame(saved).names).len == 0
  test "says what it is":
    let title = readTitle(saved)
    check title.name == "My game"
    check title.date == world.game.today
    check title.leagues == {england}
  test "is written in one go":
    let path = getTempDir() / "cm-saved-game-" & $getCurrentProcessId()
    defer: removeFile(path)
    writeFile(path, "an older game")
    world.save("My game", path)
    check findDifference(world, restore(path)) == ""
    check not fileExists(path & ".new")
  test "is refused if it is damaged":
    for place in [saved.high, saved.len div 2, 60]:
      var damaged = saved
      damaged[place] = char(ord(damaged[place]) xor 1)
      check damaged.refusal == "This saved game is damaged."
    for length in [saved.len div 3, 39]:
      check saved[0 ..< length].refusal == "This saved game is damaged."
  test "is refused if it is none":
    for data in ["", "Championship", "\0".repeat(5000)]:
      check data.refusal == "This is not a saved game."
  test "is refused if it is from a later version":
    let versionAt = saved.find('\n') + 1
    var later = saved
    later[versionAt] = '\3'
    check later.refusal == "This game was saved by a later version of the program."
