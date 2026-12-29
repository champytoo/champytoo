## The pages of teams, players and managers, and the reports of matches.

import std/options
import ../../sim/[bugs, games]
import ../../sim/matches/matches
import ../../ui/[display, languages]
import ../../world/[guests, worlds]
import ../managers/manager_career
import ../matches/match_report
import player, squad, team_pages
export showPlayer

proc showTeam*(pages: TeamPages; team: ClubId) =
  ## Show the page of a team. One that is not in a match now has a full squad meanwhile.
  let world = pages.world
  let club = world.game.clubs[team]
  if club.continent == some(defunct):
    pages.display.tell(Message(heading: club.englishLongName,
                               text: tr"No details are available since they no longer exist!"))
    return
  if club.matchPhase == noMatch: world.fillUpTeam(team)
  try: pages.showSquad(team)
  finally:
    if world.game.clubs[team].matchPhase == noMatch: world.sendGuestsAway(team)

proc showManager*(pages: TeamPages; manager: ManagerId; kept: set[Bug] = {}) =
  ## Show what a manager has done.
  let world = pages.world
  pages.display.showManagerCareer(world.game, manager, world.managerNotes[manager],
                                  writesWrongPlaces = wrongPlaceEndings in kept)

proc showReport*(pages: TeamPages; report: MatchReport) =
  ## The page tells of the current match, so another one is in its place meanwhile.
  let world = pages.world
  let current = world.current
  world.current = CurrentMatch(match: report.match, names: report.names)
  try: pages.showMatch("")
  finally: world.current = current
