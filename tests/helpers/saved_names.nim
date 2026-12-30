## The names in saved games, which later versions of the program have to find again.
##
## `tests/saves/names.txt` has a line for each field and each value of an enum that a saved game or
## the autosave ever had. `tests/record/keep_saves.nim` adds those that are new, and
## `tests/alone/toldersaves.nim` tells whoever has lost one what to do.

import std/[os, sequtils, sets, strutils]
import io/stored_values
import play/menus/game_shelf
import world/[game_store, worlds]

const
  savesFolder* = currentSourcePath.parentDir.parentDir / "saves"
  namesFile* = savesFolder / "names.txt"
  marks = {'.', '[', ']', '?', ':', '=', ' '} ## between the names in a line

proc addPlaces(places: var seq[string]; seen: var HashSet[string]; shape: Shape; path: string;
               isShort: bool) =
  case shape.kind
  of maybe: places.addPlaces(seen, shape.parts[0], path & "?", isShort)
  of row: places.addPlaces(seen, shape.parts[0], path & "[]", isShort)
  of wholeNumber, fraction, words, choice, choices, group:
    if path != "": places.add path & ": " & $shape.kind
    if isShort and seen.containsOrIncl($shape): return
    for i, name in shape.names:
      if shape.kind == group: places.addPlaces(seen, shape.parts[i], path & "." & name, isShort)
      else: places.add path & " = " & name

proc listPlaces(isShort: bool): seq[string] =
  ## Where each name is in a saved game, such as `.game.clubs.items[].cash: fraction`. In a short
  ## list, what looks the same as something before it is not taken apart again.
  var seen: HashSet[string]
  result = @[]
  result.addPlaces(seen, shapeOf(World()[]), "", isShort)
  result.addPlaces(seen, shapeOf(SaveTitle()), ".title", isShort)
  result.addPlaces(seen, shapeOf(Kept()), ".autosave", isShort)

func listStarts(places: seq[string]): HashSet[string] =
  ## All that such a line can begin with, up to one of its names.
  result = initHashSet[string]()
  for place in places:
    var start = ""
    for (part, isMark) in place.tokenize(marks):
      start.add part
      if not isMark: result.incl start

func findPresent(place: string; starts: HashSet[string]): string =
  ## The line with the names of now.
  result = ""
  for (part, isMark) in place.tokenize(marks):
    result.add(if isMark or result & part in starts: part else: part.presentName)

proc findGone*(): seq[string] =
  ## The lines of the file for which there is nothing any more.
  let starts = listPlaces(isShort = false).listStarts
  readFile(namesFile).splitLines.filterIt(it != "" and it.findPresent(starts) notin starts)

proc findNew*(): seq[string] =
  ## The lines that the file does not have yet.
  let known = readFile(namesFile).splitLines.toHashSet
  listPlaces(isShort = true).filterIt(it notin known)
