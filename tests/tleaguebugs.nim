## What the original gets wrong when it prepares the competitions of a season, and the port does
## not. There is no original behind these games.
##
## Needs nothing of the original.

import std/[options, sequtils]
import io/official_files
import play/doors
import play/competitions/[competitions_today, organizer]
import ui/game_fonts
import world/[calendars, creation, worlds]
import invented_files, quiet_display, suites

const
  (pauseBegins, pauseEnds) = (Date(year: 1997, month: 12, day: 20),
                              Date(year: 1998, month: 1, day: 8))
  clubs = 22 ## of the second division of France
  (win, draw) = (3, 1)

proc beginSeason(kept: set[Bug]): World =
  ## The first day of a season in France.
  result = create(NewWorld(leagues: {france}, random: Random(state: 1997),
                           readOfficial: openOfficial(inventedFolder)))
  let organizer = result.newOrganizer(newQuietDisplay(readGameFonts().measure), newDoors(),
                                      kept)
  organizer.playToday(organizer.display)

proc countMatches(world: World; first, last: Date): int =
  ## The matches of France's second division from one day to another.
  result = 0
  var date = first
  while date <= last:
    result += world.calendar.fixturesOn(date).countIt(
      it.competition == world.game.famous[frenchSecond])
    date = date.dayAfter

suite "the plans for a season":
  test "leave the second division of France a break in winter":
    let (now, before) = (beginSeason({}), beginSeason({noFrenchBreak}))
    for world in [now, before]:
      let today = world.game.today.get
      check world.countMatches(today, today.daysLater(365)) == clubs * (clubs - 1)
    check now.countMatches(pauseBegins, pauseEnds) == 0
    check before.countMatches(pauseBegins, pauseEnds) > 0

  test "begin with the points that the Czech Republic has won":
    for (kept, points) in {set[Bug]({}): win + draw, {extraCzechPoints}: 2 * win + draw}:
      let world = beginSeason(kept)
      let group = world.campaigns[world.game.famous[worldCupQualifiers]].tables[5]
      let line = group.lines.filterIt(
        world.game.clubs[it.club].englishShortName == "Czech Republic")[0]
      check line.points == points
