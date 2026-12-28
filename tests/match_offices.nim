## A world's matches, put together to be compared with those of the original.

import std/os
import world_days
import io/comments_file
import mode/football_year
import offices/[doors, own_backstage, own_match_day, own_people, own_year_office, team_pages]
import sim/contests
import ui/display
import world/worlds except Desk
from io/official_files import commentaryFile
from player import gameFolder

const
  (playMatchesAt*, orderTablesAt*) = (0x53290'u32, 0x6A028'u32)
  oldMistakes* = {low(OldMistake) .. high(OldMistake)}

proc newMatchOffice*(world: World; display: Display; doors: Doors; mistakes = oldMistakes;
                     differsWhenWatched = false): OwnYearOffice =
  ## With the comments on matches, and the pages of teams and players.
  let backstage = world.newBackstage(display, doors)
  backstage.mistakes = mistakes
  backstage.overflowsDemands = true
  doors.openSquad = proc (team: ClubId) = backstage.showTeam(team)
  doors.openPlayer = proc (player: PlayerId) = backstage.showPlayer(player)
  let lines = readFile(gameFolder / commentaryFile).readComments
  let day = world.newMatchDay(display, backstage, doors, lines, mistakes, callsLateCupTied = true,
                              leavesTraces = differsWhenWatched)
  day.useOldSpeeds
  if differsWhenWatched: day.differWhenWatched
  newPeople(world, display, pageBugs).newYearOffice(doors, day)

proc newMatchOffice*(days: WorldDays; mistakes = oldMistakes;
                     differsWhenWatched = false): OwnYearOffice =
  days.world.newMatchOffice(days.display, days.newPhotoDoors, mistakes, differsWhenWatched)
