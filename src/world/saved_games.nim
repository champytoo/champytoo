## Saved games. Each is one file: what it is, and then the whole world.
##
## The values in it have names, so a game from before a field was added or removed can still be
## opened. Only if something gets another meaning, the format needs a new version.

import std/[options, os]
import ../io/[bytes, counts, packing, stored_values]
import worlds

type
  SaveTitle* = object
    ## What a list of saved games shows. It is read without the rest.
    name*: string ## as the player calls it
    date*: Option[Date] ## the day in the game
    leagues*: set[Country] ## that are played
  SavedGameError* = object of CatchableError
    ## The file is no saved game, or not one that can be opened. The text is for the player.

const
  signature = "Championship Manager 97/98 saved game\n"
  version = 1
  unfinished = ".new" ## behind the name of a file that is still being written

func checksum(data: string): uint64 =
  ## A number that is another one if anything in the data is (FNV-1a).
  const (start, factor) = (0xCBF29CE484222325'u64, 0x100000001B3'u64)
  result = start
  for letter in data: result = (result xor uint64(ord(letter))) * factor

func titleOf(world: World; name: string): SaveTitle =
  result = SaveTitle(name: name, date: world.game.today)
  for country, league in world.game.leagues:
    if league.isPlayed: result.leagues.incl country

func putText(data: var string; text: string) =
  data.putCount text.len
  data.add text

func toSavedGame*(world: World; name: string): string =
  ## A world as the contents of a file.
  var contents: string
  contents.putText toStored(world.titleOf(name))
  contents.add pack(toStored(world[]))
  result = signature
  result.putCount version
  let start = result.len
  result.setLen(start + sizeof(uint64))
  result.write(start, checksum(contents))
  result.add contents

func openContents(data: string): Cursor =
  ## Check that it is a whole saved game, and go to what is in it.
  if data.len < signature.len or data[0 ..< signature.len] != signature:
    raise newException(SavedGameError, "This is not a saved game.")
  result = Cursor(data: data, at: signature.len)
  if result.takeCount > version:
    raise newException(SavedGameError, "This game was saved by a later version of the program.")
  let expected = result.takeBytes(sizeof(uint64)).read(0, uint64)
  if checksum(data[result.at .. ^1]) != expected:
    raise newException(SavedGameError, "This saved game is damaged.")

template explain(body: untyped) =
  ## Tell the player in plain words if the data make no sense.
  try: body
  except StoredError as error:
    raise newException(SavedGameError, "This saved game cannot be read: " & error.msg & ".")

func readTitle*(data: string): SaveTitle =
  ## What a saved game is.
  explain:
    var contents = data.openContents
    readStored(contents.takeBytes(contents.takeCount), result)

func readSavedGame*(data: string): World =
  ## The world in a saved game.
  result = World()
  explain:
    var contents = data.openContents
    discard contents.takeBytes(contents.takeCount)
    readStored(unpack(contents.takeBytes(contents.left)), result[])

proc save*(world: World; name, path: string) =
  ## Write a game to a file. What was there stays until all of it is written.
  writeFile(path & unfinished, world.toSavedGame(name))
  moveFile(path & unfinished, path)

proc restore*(path: string): World = readSavedGame(readFile(path))
  ## The game in a file.
