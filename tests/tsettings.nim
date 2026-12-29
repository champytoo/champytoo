## The command line, and what the app does without one.
##
## Needs nothing of the original.

import app/settings
import sim/bugs
import suites

suite "the settings":
  test "let selected controls glow, and keep no bug":
    let settings = readSettings(@[])
    check settings.hasGlow
    check settings.keptBugs == {}

  test "come from the command line":
    let settings = readSettings(@["--no-glow", "--keep-bug=" & $wrongFouler])
    check not settings.hasGlow
    check settings.keptBugs == {wrongFouler}
    check readSettings(@["--light-mixing=0.5"]).lightMixing == 0.5
    check readSettings(@["--translation=a=b.po"]).translationFile == "a=b.po"
    expect ValueError: discard readSettings(@["--light-mixing=2"])
    expect ValueError: discard readSettings(@["--resume"])
