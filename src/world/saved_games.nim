## Saved games. Each is one file: what it is, and then the whole world.
##
## The values in it have names, so a game from before a field was added or removed can still be
## opened. Only if something gets another meaning, the format needs a new version.

import std/options
import ../io/[counts, packing, sealed_files, stored_values]
import ../ui/languages
import worlds

type
  SavedGameError* = object of CatchableError
    ## A saved game cannot be opened. The text is for the player.
  SaveTitle* = object
    ## What a list of saved games shows. It is read without the rest.
    name*: string ## as the player calls it
    date*: Option[Date] ## the day in the game
    leagues*: set[Country] ## that are played

const
  signature = "ChampyToo saved game\n"
  version = 1
  complaints: array[SealProblem, Text] = [english"This is not a saved game.",
    english"This game was saved by a later version of the program.",
    english"This saved game is damaged."]

func titleOf(world: World; name: string): SaveTitle =
  result = SaveTitle(name: name, date: world.game.today)
  for country, league in world.game.leagues:
    if league.isPlayed: result.leagues.incl country

func toSavedGame*(world: World; name: string): string =
  ## A world as the contents of a file.
  let title = toStored(world.titleOf(name))
  var contents: string
  contents.putCount title.len
  contents.add title
  contents.add pack(toStored(world[]))
  seal(contents, signature, version)

template explain(body: untyped) =
  ## Tell the player in plain words if the data are no good.
  try: body
  except SealError as error: raise newException(SavedGameError, complaints[error.problem].tr)
  except StoredError as error:
    raise newException(SavedGameError,
                       tr("This saved game cannot be read: {reason}.", reason = error.msg))

func readTitle*(data: string): SaveTitle =
  ## What a saved game is.
  result = SaveTitle()
  explain:
    var contents = Cursor(data: data.openSeal(signature, version))
    readStored(contents.takeBytes(contents.takeCount), result)

func readSavedGame*(data: string): World =
  ## The world in a saved game.
  result = World()
  explain:
    var contents = Cursor(data: data.openSeal(signature, version))
    discard contents.takeBytes(contents.takeCount)
    readStored(unpack(contents.takeBytes(contents.left)), result[])

proc save*(world: World; name, path: string) =
  ## Write a game to a file. Raises a `SavedGameError` if that is not possible, and then what was
  ## there before is still there.
  let data = world.toSavedGame(name)
  try: replaceFile(path, data)
  except IOError, OSError:
    raise newException(SavedGameError,
                       tr("The game could not be saved. Perhaps the disk is full, or nobody may " &
                          "write to the folder of the saved games."))

proc restore*(path: string): World = readSavedGame(readFile(path))
  ## The game in a file.
