## The command line, and what the app does without one.

import std/unittest
import app/settings
import host/fixes

suite "the settings":
  test "go on from the autosave, with the port's own pages and shortcuts":
    let settings = readSettings(@[])
    check settings.session.resume
    check settings.session.original.showsOwnPages
    check settings.session.original.takesShortcuts
    check settings.session.original.keptBugs == {}

  test "come from the command line":
    let settings = readSettings(@["--no-resume", "--keep-bug=" & $lostNames])
    check not settings.session.resume
    check settings.session.original.keptBugs == {lostNames}
    expect ValueError: discard readSettings(@["--resume"])
