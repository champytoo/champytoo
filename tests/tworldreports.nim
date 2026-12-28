## The page about a match of a world, during it and later, against the original's.

import std/[options, os]
import known_runs, pairs, player, states, suites, visits, walks, world_days
import host/[computer, controls, input, layout, live_facts, processor]
import play/doors
import play/matches/match_report
import play/teams/team_pages
import original_saves/original_memory
import sim/clubs
import sim/matches/matches
import ui/[match_report, player_counts, tactics]
from ui/bars import doneTarget
from world/worlds import World

const
  showReportAt = 0x20868'u32
  rateMatchAt = 0x1E6B0'u32
  loadReportAt = 0x3BDF4'u32
  hintedCounts = [passesMade, tacklesAgainstChance, overallRating]
  emptyPlace = (x: 320, y: 70)
  views = [awayPlayersView, homePlayersView, incidentsView, statisticsView, ratingsView]
  mostReports = 12

proc pointAt(pages: Pair; count: Count; where: string) =
  ## Move the pointer to a heading of the numbers of the players.
  pages.act(where, proc (player: Player) =
    let place = player.computer.memory.readControl(countTargets.a + ord(count)).middle
    player.moveMouse(MouseState(x: place.x, y: place.y))
    player.wait)

proc pointNowhere(pages: Pair; where: string) =
  pages.act(where, proc (player: Player) =
    player.moveMouse(MouseState(x: emptyPlace.x, y: emptyPlace.y))
    player.wait)

proc lookThrough(pages: Pair; where: string) =
  ## Look at all that is said about a match.
  for view in views:
    let place = where & ", " & $view
    pages.press(ord(view), place)
    if view != awayPlayersView: continue
    for count in hintedCounts: pages.pointAt(count, place & ", " & $count)
    pages.pointNowhere(place & ", no hint")

proc openReport(visit: TeamVisit; number: int) =
  ## The original reads a report into the place of the current match.
  let (days, doors, where) = (visit.days, visit.parts.doors, "report " & $number)
  let report = visit.world.reports[number - 1]
  days.walkStep(where,
    proc () =
      let (computer, memory) = (days.hosted, days.hosted.memory)
      computer.call(loadReportAt, {eax: memory.readSlot, edx: number - 1})
      memory.writeBytes(textPlace, "\0")
      computer.call(showReportAt, {eax: int(textPlace)}),
    proc () = doors.openReport(report),
    proc (pages: Pair) =
      pages.lookThrough(where)
      pages.press(doneControl, where & ", done"))

func pickReports(world: World): seq[int] =
  ## Some of all, so that everything that can happen is in one of them, and some with penalties.
  result = @[]
  var (kinds, shootouts) = (default(set[IncidentKind]), 0)
  for i, report in world.reports:
    var isNew = false
    for incident in report.match.incidents:
      if incident.kind notin kinds: isNew = true
      kinds.incl incident.kind
    if report.match.period == shootout and shootouts < 2:
      isNew = true
      inc shootouts
    if (isNew or i mod 97 == 0) and result.len < mostReports: result.add i + 1

proc stopMatch(visit: TeamVisit; title: string; walk: proc (pages: Pair)) =
  ## Look at the match that is played now.
  let (days, teamPages) = (visit.days, visit.parts.teamPages)
  days.walkStep(title, proc () =
    discard days.hosted.call(rateMatchAt, {eax: ord(false)})
    days.hosted.memory.writeBytes(textPlace, title & "\0")
    discard days.hosted.call(showReportAt, {eax: int(textPlace)}),
    proc () =
      teamPages.ratePlayers
      teamPages.showMatch(title), walk)

suite "the page about a match in a world":
  for month in ["1998-03", "1998-06"]:
    comparedTest "is the original's, " & month:
      let path = seasonFolder / month
      if not fileExists(path): skip()
      else:
        let visit = newTeamVisit(path)
        let picked = visit.world.pickReports
        check picked.len > 3
        for number in picked: visit.openReport(number)
        visit.close

  comparedTest "is the original's during a match, and leads to both teams":
    let visit = newTeamVisit(inMatch)
    const (captain, substitute) = (10, 12)
    visit.change(arsenal, proc (club: var Club) = club.captain = captain)
    let ours = visit.world.current.match.findSide(arsenal).get
    visit.stopMatch("Half Time", proc (pages: Pair) =
      pages.lookThrough("at half time")
      pages.press(tacticsTargets[ours.other], "the other team")
      pages.press(doneControl, "the other team, done")
      pages.press(tacticsTargets[ours], "our team")
      pages.act("the captain goes off", proc (player: Player) =
        player.drag(shirtTarget + substitute - 1, shirtTarget + captain - 1))
      pages.press(doneControl, "our team, done")
      pages.press(yesControl, "our team, sure")
      pages.press(doneControl, "the new captain")
      pages.press(doneTarget, "at half time, done"))
    visit.compareGames("the change of a team")
    visit.close
