## The command line, and what the app does without one.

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
    check readSettings(@["--port"]).hasGlow
    expect ValueError: discard readSettings(@["--resume"])
