## The command line, and what the app does without one.

import app/settings
import sim/bugs
import suites

suite "the settings":
  test "let the port play without the original":
    check not readSettings(@[]).usesOriginal
    check not readSettings(@["--port"]).usesOriginal
    check readSettings(@["--original"]).usesOriginal

  test "go on from the autosave, with the port's own pages and shortcuts":
    let settings = readSettings(@[])
    check settings.session.resume
    check settings.hasGlow
    check settings.session.original.showsOwnPages
    check settings.session.original.takesShortcuts
    check settings.session.original.keptBugs == {}

  test "come from the command line":
    let settings = readSettings(@["--no-resume", "--no-glow", "--keep-bug=" & $lostNames])
    check not settings.session.resume
    check not settings.hasGlow
    check settings.keptBugs == {lostNames}
    check settings.session.original.keptBugs == {lostNames}
    expect ValueError: discard readSettings(@["--resume"])
