## The year of a world, put together so that its matches can be compared with those of the original.

import std/os
import world_days
import io/comments_file
import play/doors
import play/days/[everybody, football_year]
import play/matches/match_host
import play/teams/[opened_pages, team_pages]
import sim/matches/contests
import ui/display
import world/worlds
from io/game_files import commentaryFile
from player import gameFolder

const
  (playMatchesAt*, orderTablesAt*) = (0x53290'u32, 0x6A028'u32)

proc newMatchYear*(world: World; display: Display; doors: Doors; kept = pageBugs;
                   differsWhenWatched = false): WorldYear =
  ## With the comments on matches, and the pages of teams and players. Some bugs of the original can
  ## be `kept` in the matches.
  let teamPages = world.newTeamPages(display, doors, kept)
  doors.openSquad = proc (team: ClubId) = teamPages.showTeam(team)
  doors.openPlayer = proc (player: PlayerId) = teamPages.showPlayer(player)
  let lines = readFile(gameFolder / commentaryFile).readComments
  let host = teamPages.newMatchHost(lines, leavesTraces = differsWhenWatched)
  host.useOldSpeeds
  if differsWhenWatched: host.differWhenWatched
  newPeople(world, display, pageBugs).newWorldYear(doors, host)

proc newMatchYear*(days: WorldDays; kept = pageBugs;
                   differsWhenWatched = false): WorldYear =
  days.world.newMatchYear(days.display, days.newPhotoDoors, kept, differsWhenWatched)
