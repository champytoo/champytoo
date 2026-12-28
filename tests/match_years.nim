## The year of a world, put together so that its matches can be compared with those of the original.

import std/os
import world_days
import io/comments_file
import play/doors
import play/days/[everybody, football_year, world_year]
import play/matches/match_host
import play/teams/[opened_pages, team_pages]
import sim/contests
import ui/display
import world/worlds
from io/official_files import commentaryFile
from player import gameFolder

const
  (playMatchesAt*, orderTablesAt*) = (0x53290'u32, 0x6A028'u32)
  oldMistakes* = {low(OldMistake) .. high(OldMistake)}

proc newMatchYear*(world: World; display: Display; doors: Doors; mistakes = oldMistakes;
                   differsWhenWatched = false): WorldYear =
  ## With the comments on matches, and the pages of teams and players.
  let teamPages = world.newTeamPages(display, doors)
  teamPages.mistakes = mistakes
  teamPages.overflowsDemands = true
  doors.openSquad = proc (team: ClubId) = teamPages.showTeam(team)
  doors.openPlayer = proc (player: PlayerId) = teamPages.showPlayer(player)
  let lines = readFile(gameFolder / commentaryFile).readComments
  let host = world.newMatchHost(display, teamPages, doors, lines, mistakes, callsLateCupTied = true,
                                leavesTraces = differsWhenWatched)
  host.useOldSpeeds
  if differsWhenWatched: host.differWhenWatched
  newPeople(world, display, pageBugs).newWorldYear(doors, host)

proc newMatchYear*(days: WorldDays; mistakes = oldMistakes;
                   differsWhenWatched = false): WorldYear =
  days.world.newMatchYear(days.display, days.newPhotoDoors, mistakes, differsWhenWatched)
