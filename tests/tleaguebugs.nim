## What the original gets wrong when it prepares the competitions of a season, and the port does
## not. There is no original behind these games.
##
## Needs nothing of the original.

import std/sequtils
import io/official_files
import offices/[competition_office, competitions_today, doors]
import ui/game_fonts
import world/[creation, worlds]
import invented_files, quiet_display, suites

const (win, draw) = (3, 1)

proc beginSeason(kept: set[Bug]): World =
  ## The first day of a season in France.
  result = create(NewWorld(leagues: {france}, random: Random(state: 1997),
                           readOfficial: openOfficial(inventedFolder)))
  let office = result.newCompetitionOffice(newQuietDisplay(readGameFonts().measure), newDoors(),
                                           kept)
  office.playToday(office.display)

suite "the plans for a season":
  test "begin with the points that the Czech Republic has won":
    for (kept, points) in {set[Bug]({}): win + draw, {extraCzechPoints}: 2 * win + draw}:
      let world = beginSeason(kept)
      let group = world.campaigns[world.game.famous[worldCupQualifiers]].tables[5]
      let line = group.lines.filterIt(
        world.game.clubs[it.club].englishShortName == "Czech Republic")[0]
      check line.points == points
