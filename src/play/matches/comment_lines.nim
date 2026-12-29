## All that can be said about a match.

import std/sequtils
import ../../io/[comments_file, official_files]
import ../../ui/languages

const
  ownLines = ownCommentary.readComments
  ownTexts = ownLines.mapIt(it.text)

proc translateOwnLines(): seq[CommentLine] =
  result = ownLines
  for line in result.mitems: line.text = line.text.trOneOf(ownTexts)

proc readLines*(official: ReadOfficial): seq[CommentLine] =
  ## The comments in the files of the game. Those are English, so another language has the program's
  ## own ones, if somebody has translated them.
  if isTranslated():
    let translated = translateOwnLines()
    if translated != ownLines: return translated
  official(commentaryFile).readComments
