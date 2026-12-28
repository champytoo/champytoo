## The game's file of comments on a match, `ENG_MTCH.TXT`: each in quotes, such as
## `"0100AFree kick to <T>"`. The rest of the file is notes for whoever writes in it.

import std/strutils
import texts

type
  Pause* = enum
    ## How long a comment stays.
    shortPause, pause, longPause
  CommentLine* = object
    number*: int ## tells what has happened; there are several for each
    pause*: Pause
    text*: string

const
  digits = 4
  shortest = digits + 1

func readComment(line: string): CommentLine =
  ## A line without its quotes. Any other letter means a short pause.
  let pause = case line[digits]
    of 'A': longPause
    of 'B': pause
    else: shortPause
  CommentLine(number: line[0 ..< digits].parseInt, pause: pause, text: line[shortest .. ^1])

func readComments*(contents: string): seq[CommentLine] =
  ## All comments of the file in their order.
  result = @[]
  for line in contents.decode.splitLines:
    let parts = line.split('"')
    if parts.len > 2 and parts[1].len >= shortest: result.add parts[1].readComment
