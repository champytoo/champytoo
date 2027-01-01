## The other files that a new game begins with: names for players who are made up, the sentences of
## the match commentary, and what players did in past seasons.

import std/strutils
import ../sim/name_book
import ../sim/start/entries
import bytes, databases, official_databases, texts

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
    elif line != "" and line == line.toCapitals: country = line.inEnglish

type CommentLanguage* = enum
  ## Those in which Championship Manager was sold.
  english = "English", french = "French", italian = "Italian", dutch = "Dutch"
  portuguese = "Portuguese"

func readCommentary*(data: string): seq[string] =
  ## The sentences of `ENG_MTCH.TXT`, each one between quotation marks. All else is for its writers.
  result = @[]
  for line in data.splitLines:
    let parts = line.decode.split('"')
    if parts.len > 2: result.add parts[1]

func guessLanguage*(commentary: string): CommentLanguage =
  ## The one whose most usual words are in the sentences more often than those of the others.
  const usualWords: array[CommentLanguage, array[2, string]] = [
    ["the", "his"], ["le", "est"], ["il", "di"], ["het", "een"], ["uma", "do"]]
  var counts = default(array[CommentLanguage, int])
  for sentence in commentary.readCommentary:
    for word in sentence.toLowerAscii.splitWhitespace:
      for language, words in usualWords:
        if word in words: inc counts[language]
  counts.find(counts.max).CommentLanguage

func takeByte(cursor: var Cursor): int = int(cursor.takeNumber(uint8))

func takeText(cursor: var Cursor): string = cursor.takeBytes(cursor.takeByte).decode
  ## A text after its length.

func takeSpells(cursor: var Cursor; season: DatabaseSeason): seq[Spell] =
  ## Each has its year in front. A star before the club says that he was there on loan. Without a
  ## real name it is the same as before.
  const noMore = 0xFF
  var isOnLoan = false
  while true:
    let year = cursor.takeByte
    if year == noMore: return
    var club = cursor.takeText
    if club.len > 1: isOnLoan = club.startsWith('*')
    else: club = ""
    club.removePrefix('*')
    let games = cursor.takeByte
    result.add Spell(year: firstYear + year + season.yearsAdded, club: club, isOnLoan: isOnLoan,
                     games: games,
                     goals: cursor.takeByte)

func takeCareer(cursor: var Cursor; hasCaps: bool; season: DatabaseSeason): CareerEntry =
  result = CareerEntry(name: cursor.takeText, country: cursor.takeText,
                       born: cursor.takeText.toDate(season))
  if hasCaps:
    result.caps = cursor.takeByte
    result.goals = cursor.takeByte
  result.spells = cursor.takeSpells(season)

func readCareers*(data: string; hasCaps = true; season = usualSeason): seq[CareerEntry] =
  ## All of `PLHIST98.BIN`, or of `PLHIST.BIN`, which does not say how often players were capped. If
  ## the end of the file is missing, these are the careers before that.
  var cursor = Cursor(data: data)
  result = @[]
  try:
    for _ in 1 .. int(cursor.takeNumber(int16)): result.add cursor.takeCareer(hasCaps, season)
  except StoredError: discard
