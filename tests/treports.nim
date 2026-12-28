## The page about a match, against the original's: matches of real days, some decided by penalties.

import std/[options, os]
import host/[computer, controls, input, layout, processor]
import original_saves/[match_reader, original_memory]
import sim/[matches, rounds]
import ui/[match_report, player_counts]
import match_days, pairs, player, states, suites

const
  showReportAt = 0x20868'u32
  leaveAloneAt = 0xA44965'u32.listed ## or pages without a manager close by themselves
  titles = ["", "Half Time"]
  hintedCounts = [passesMade, tacklesAgainstChance, overallRating]
  emptyPlace = (x: 320, y: 70)
  # The matches of a day that are played, and those among them that are looked at.
  someMatches = [("1997-08", 9, 13, @[4, 11, 13]), ("1998-03", 7, 16, @[0, 3, 7, 16])]
  allKinds = {goal, goalByOpponent, penaltyGoal, penaltyMissed, dismissal, injury}
  views = [awayPlayersView, homePlayersView, incidentsView, statisticsView, ratingsView]

proc playDay(month: string; day, last: int; rule = none(AfterDraw)): Pair =
  ## The state after the first matches of a day were played, by both in the same way.
  result = newPair(seasonFolder / month)
  result.ignoresAnswers = true
  result.clearUnknowns
  result.doBoth(proc (computer: Computer): seq[Note] =
    result = @[]
    for match in 0 .. last: result.add computer.playMatch(day, match, rule))
  for player in [result.original, result.port]:
    player.computer.memory.write(leaveAloneAt, 1'u8)

proc pointAt(pair: Pair; count: Count; where: string) =
  ## Move the pointer to a heading of the numbers of the players.
  pair.act(where, proc (player: Player) =
    let place = player.computer.memory.readControl(countTargets.a + ord(count)).middle
    player.moveMouse(MouseState(x: place.x, y: place.y))
    player.wait)

proc pointNowhere(pair: Pair; where: string) =
  pair.act(where, proc (player: Player) =
    player.moveMouse(MouseState(x: emptyPlace.x, y: emptyPlace.y))
    player.wait)

proc checkReport(pair: Pair; match: int; where: string) =
  ## Look at all that is said about a match.
  for player in [pair.original, pair.port]:
    player.computer.memory.showKept(match)
    player.computer.memory.writeBytes(textPlace, titles[match mod titles.len] & "\0")
  pair.begin(showReportAt, {eax: int(textPlace)}, where)
  for view in views:
    let place = where & ", " & $view
    pair.press(ord(view), place)
    if view != awayPlayersView: continue
    for count in hintedCounts: pair.pointAt(count, place & ", " & $count)
    pair.pointNowhere(place & ", no hint")
  require pair.press(doneControl, where & ", done").isSome

suite "the page about a match":
  test "is the original's":
    var kinds: set[IncidentKind]
    for (month, day, last, matches) in someMatches:
      let pair = playDay(month, day, last)
      for match in matches:
        pair.checkReport(match, month & ", match " & $match)
        for incident in pair.port.computer.memory.readMatch.incidents: kinds.incl incident.kind
      pair.compareEverything(scratch = timesOfDay)
    check allKinds <= kinds

  test "is the original's after penalties":
    const last = 6
    let pair = playDay("1997-11", 4, last, some(penaltyShootout))
    for match in 0 .. last: pair.checkReport(match, "match " & $match)
    pair.compareEverything(scratch = timesOfDay)
