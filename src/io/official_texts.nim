## The other files that a new game begins with: names for players who are made up, the sentences of
## the match commentary, and what players did in past seasons.

import std/strutils
import ../sim/name_book
import ../sim/start/entries
import bytes, official_databases, texts

const firstYear = 1900

func readExtraNames*(data: string): seq[NameEntry] =
  ## The names of `EXNMES.TXT`. A line in capitals has a country, and those after it a name from
  ## there, such as `Ahmetaj,Edmond`.
  var country = ""
  result = @[]
  for bytes in data.splitLines:
    let line = bytes.decode.strip
    if ',' in line:
      let parts = line.split(',', maxsplit = 1)
      result.add NameEntry(country: country, familyName: parts[0], firstName: parts[1])
    elif line != "" and line == line.toCapitals: country = line

func readCommentary*(data: string): seq[string] =
  ## The sentences of `ENG_MTCH.TXT`, each one between quotation marks. All else is for its writers.
  result = @[]
  for line in data.splitLines:
    let parts = line.decode.split('"')
    if parts.len > 2: result.add parts[1]

type Cursor = object
  ## How far a file is read.
  data: string
  at: int

func readByte(cursor: var Cursor): int =
  result = int(cursor.data.read(cursor.at, uint8))
  inc cursor.at

func readText(cursor: var Cursor): string =
  ## A text after its length.
  let length = cursor.readByte
  result = cursor.data[cursor.at ..< cursor.at + length].decode
  cursor.at += length

func readSpells(cursor: var Cursor): seq[Spell] =
  ## Each has its year in front. A star before the club says that he was there on loan. Without a
  ## real name it is the same as before.
  const noMore = 0xFF
  var isOnLoan = false
  while true:
    let year = cursor.readByte
    if year == noMore: return
    var club = cursor.readText
    if club.len > 1: isOnLoan = club.startsWith('*')
    else: club = ""
    club.removePrefix('*')
    let games = cursor.readByte
    result.add Spell(year: firstYear + year, club: club, isOnLoan: isOnLoan, games: games,
                     goals: cursor.readByte)

func readCareers*(data: string; hasCaps = true): seq[CareerEntry] =
  ## All of `PLHIST98.BIN`, or of `PLHIST.BIN`, which does not say how often players were capped.
  var cursor = Cursor(data: data, at: sizeof(int16))
  result = @[]
  for _ in 1 .. int(data.read(0, int16)):
    var entry = CareerEntry(name: cursor.readText, country: cursor.readText,
                            born: cursor.readText.toDate)
    if hasCaps:
      entry.caps = cursor.readByte
      entry.goals = cursor.readByte
    entry.spells = cursor.readSpells
    result.add entry
