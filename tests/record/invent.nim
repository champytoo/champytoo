## Write the files of an invented game, to play with where there is no copy of the original:
##
##     tools/bin/nim c -r tests/record/invent.nim work/invented [SEED]
##     tools/bin/nim c -r src/champytoo.nim
##
## Then bring it into the program with `Import Game Data`, where one can type the folder's name.

import std/[os, sequtils, strutils]
import invented/invented_game

const usualSeed = 1997

if paramCount() == 0: quit "Where to? Name a folder."
let folder = paramStr(1)
if toSeq(walkDir(folder)).anyIt(it.path.toLowerAscii.endsWith(".exe")):
  quit "There is a real game in " & folder & ", which this would write over."
folder.writeInventedGame(if paramCount() > 1: paramStr(2).parseInt else: usualSeed)
