## The game's file of comments on a match, `ENG_MTCH.TXT`: each in quotes, such as
## `"0100AFree kick to <T>"`. The rest of the file is notes for whoever writes in it.
##
## `<T>` stands for a name, and `|` for a pause between two parts of a comment.

import std/strutils
import texts

type
  Pause* = enum
    ## How long a comment stays.
    shortPause, pause, longPause
  PartNumber* = range[0 .. 15]
  CommentLine* = object
    number*: int ## tells what has happened; there are several for each
    pause*: Pause
    text*: string ## with `{1}` for the first name, `{2}` for the next one and so on
    goalParts*: set[PartNumber] ## that say that there is a goal

const
  nameMark = "<T>"
  partMark* = '|'
  goalMark = "Goal for"
  digits = 4
  shortest = digits + 1

func numberNames(text: string): string =
  ## Tell the names apart, as they can have another order in another language.
  let parts = text.split(nameMark)
  result = ""
  for i, part in parts:
    if i > 0: result.add "{" & $i & "}"
    result.add part

func findGoals(text: string): set[PartNumber] =
  let parts = text.split(partMark)
  result = {}
  for i, part in parts:
    if goalMark in part and i <= high(PartNumber): result.incl i

func readComment(line: string): CommentLine =
  ## A line without its quotes. Any other letter means a short pause.
  let pause = case line[digits]
    of 'A': longPause
    of 'B': pause
    else: shortPause
  let text = line[shortest .. ^1]
  CommentLine(number: line[0 ..< digits].parseInt, pause: pause, text: text.numberNames,
              goalParts: text.findGoals)

func isComment(line: string): bool =
  ## Does it begin as each comment has to?
  line.len >= shortest and line[0 ..< digits].allCharsInSet(Digits)

func readComments*(contents: string): seq[CommentLine] =
  ## All comments of the file in their order.
  result = @[]
  for line in contents.decode.splitLines:
    let parts = line.split('"')
    if parts.len > 2 and parts[1].isComment: result.add parts[1].readComment
