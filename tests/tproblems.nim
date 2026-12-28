## What a player can send along when the program fails.
##
## Needs nothing of the original.

import std/strutils
import app/[about, problems]
import suites

suite "the report of a problem":
  test "says what was raised, and where in the program":
    var origin = ""
    try: raise newException(ValueError, "broken")
    except ValueError as problem: origin = problem.findOrigin
    check origin.startsWith("ValueError at 0x")
    check origin.count(" 0x") > 2 # whoever called is there too
  test "says which version it was":
    check version.count('.') == 2
