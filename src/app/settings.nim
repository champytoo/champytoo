## What the player asks for on the command line.

import std/strutils
import ../sim/bugs

type Settings* = object
  hasGlow* = true ## around what the controller has selected
  keptBugs*: set[Bug] ## that are to be as in the original

proc readSettings*(arguments: seq[string]): Settings =
  ## What the command line asks for.
  result = Settings() # or the options would not start with their own defaults
  for argument in arguments:
    if argument == "--no-glow": result.hasGlow = false
    elif argument == "--port": discard # what this asked for is the usual way now
    elif argument.startsWith("--keep-bug="):
      result.keptBugs.incl parseEnum[Bug](argument.split('=')[1])
    else: raise newException(ValueError, "unknown option: " & argument)
