## Single rules, asked about all players of the invented game, against recordings of what the
## original did with them. `rules_beside.nim` tells how to record that again when that game changes.
##
## Needs nothing of the original.

import std/[os, strutils]
import invented_rules, invented_worlds, lone_days, recordings, suites

proc findDifferences(rule: InventedRule): string =
  ## What is not as the original left it. The first part tells enough, as the next ones follow.
  result = ""
  let recording = readRecording(ruleRecordings / $rule)
  if not recording.isOf(inventedFolder): return "it was recorded in another invented game"
  let world = newInventedWorld(ruleLeagues, kept = pageBugs)
  var reading = recording.read
  for part in parts:
    world.change(rule, part)
    world.perform(rule, part)
    world.putInOrder
    let differences = reading.findDifferences(world)
    if differences.len > 0: return "part " & $part & ": " & differences.join(", ")
  doAssert reading.isOver

suite "single rules in the invented game":
  for rule in InventedRule:
    test "do the same as the original's about " & $rule: check findDifferences(rule) == ""
