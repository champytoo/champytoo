## The files with the past of everybody, in the form that the original's own routines read them. A
## new game begins with empty ones, but for what the players did.

import std/options
import ../io/[layouts, official_texts, records]
import ../sim/[career_intake, careers, games, name_book]
import computer, creation_bridge, disk, live_game, live_name_book

type HistoryFile* = enum
  matchFacts = "mchfax", clubHistories = "clhist", playerHistories = "plhist"
  managerHistories = "mghist"

const
  sizes: array[HistoryFile, tuple[records, size: int]] = [(7000, 0x887), (2300, 0x13DD),
    (10000, 0x2D0), (400, 0xA9EC)]
  seasonSize = 24 ## of a season in the history of a player

func nameIn(file: HistoryFile; slot: int): string = $file & $slot & ".s16"

func emptyContents(file: HistoryFile): string =
  newString(sizes[file].records * sizes[file].size)

proc createEmpty*(computer: Computer; file: HistoryFile; slot: int) =
  computer.disk.replaceWritten(file.nameIn(slot), file.emptyContents)

func store(contents: var string; id: PlayerId; career: Career) =
  for number, season in career:
    var bytes = newString(seasonSize)
    bytes.writeFields(season)
    let start = int(id) * sizes[playerHistories].size + number * seasonSize
    contents[start ..< start + seasonSize] = bytes

proc createCareers*(computer: Computer; slot: int; losesSingleNames: bool) =
  ## What the players did before the game, as far as it is known.
  let memory = computer.memory
  var game = memory.readGame
  let book = memory.readBook.book
  let clubsByName = book.index(clubs)
  var reader = game.newReader(book.index(nations), clubsByName, clubsByName.findUnknownClub,
                              losesSingleNames)
  var contents = playerHistories.emptyContents
  for entry in computer.readOfficial("plhist98.bin").readCareers:
    let found = reader.take(game, entry)
    if found.isNone: continue
    contents.store(found.get.id, found.get.career)
    memory.writePlayer(found.get.id, game.players[found.get.id])
  computer.disk.replaceWritten(playerHistories.nameIn(slot), contents)
