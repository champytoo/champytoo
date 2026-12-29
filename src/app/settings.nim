## What the player asks for on the command line.

import std/strutils
import ../sim/bugs
from shrinking import Strength

type Settings* = object
  hasGlow* = true ## around what the controller has selected
  lightMixing*: Strength = 1 ## how far colors are mixed as light where the window needs it
  keptBugs*: set[Bug] ## that are to be as in the original
  translationFile*: string ## with the texts of another language, or "" for English

proc readStrength(text: string): Strength =
  let number = parseFloat(text)
  if number notin Strength.low .. Strength.high:
    raise newException(ValueError, "not a number from 0 to 1: " & text)
  number

proc readSettings*(arguments: seq[string]): Settings =
  ## What the command line asks for.
  result = Settings() # or the options would not start with their own defaults
  for argument in arguments:
    if argument == "--no-glow": result.hasGlow = false
    elif argument.startsWith("--light-mixing="):
      result.lightMixing = readStrength(argument.split('=')[1])
    elif argument.startsWith("--keep-bug="):
      result.keptBugs.incl parseEnum[Bug](argument.split('=')[1])
    elif argument.startsWith("--translation="): result.translationFile = argument.split('=', 1)[1]
    else: raise newException(ValueError, "unknown option: " & argument)
