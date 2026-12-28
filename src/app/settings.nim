## What the player asks for on the command line.

import std/[os, strutils]
import ../sim/bugs
import folders, session

type Settings* = object
  isVerbose*: bool
  hasGlow* = true ## around what the controller has selected
  usesOriginal*: bool ## the original plays, in an emulator, with the port's pages and rules
  keptBugs*: set[Bug] ## that are to be as in the original
  session*: SessionOptions

proc readSettings*(arguments: seq[string]): Settings =
  ## What the command line asks for.
  result = Settings() # or the options would not start with their own defaults
  result.session.autosavePath = saveFolder() / "autosave"
  for argument in arguments:
    if argument == "--verbose": result.isVerbose = true
    elif argument == "--no-glow": result.hasGlow = false
    elif argument == "--original": result.usesOriginal = true
    elif argument == "--port": discard # what this asked for is the usual way now
    elif argument == "--no-resume": result.session.resume = false
    elif argument.startsWith("--keep-bug="):
      result.keptBugs.incl parseEnum[Bug](argument.split('=')[1])
    else: raise newException(ValueError, "unknown option: " & argument)
  result.session.original.keptBugs = result.keptBugs
