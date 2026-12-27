## What the player asks for on the command line.

import std/[os, strutils]
import ../host/fixes
import folders, session

type Settings* = object
  isVerbose*: bool
  hasGlow* = true ## around what the controller has selected
  isPort*: bool ## the port plays alone, without the original: unfinished
  session*: SessionOptions

proc readSettings*(arguments: seq[string]): Settings =
  ## What the command line asks for.
  result = Settings() # or the options would not start with their own defaults
  result.session.autosavePath = saveFolder() / "autosave"
  for argument in arguments:
    if argument == "--verbose": result.isVerbose = true
    elif argument == "--no-glow": result.hasGlow = false
    elif argument == "--port": result.isPort = true
    elif argument == "--no-resume": result.session.resume = false
    elif argument.startsWith("--keep-bug="):
      result.session.original.keptBugs.incl parseEnum[Bug](argument.split('=')[1])
    else: raise newException(ValueError, "unknown option: " & argument)
