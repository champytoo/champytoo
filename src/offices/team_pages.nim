## The pages of teams, players and managers, and the reports of matches.

import std/options
import ../mode/[backstage, manager_career, match_report]
import ../sim/[bugs, games, matches]
import ../ui/[display, ground_photos, match_rules]
import ../world/guests
import ../world/worlds except Desk
import doors, own_backstage, player, squad
export showPlayer

proc showTeam*(backstage: OwnBackstage; team: ClubId) =
  ## Show the page of a team. One that is not in a match now has a full squad meanwhile.
  let world = backstage.world
  let club = world.game.clubs[team]
  if club.continent == some(defunct):
    backstage.display.tell(Message(heading: club.englishLongName,
                                   text: "No details are available since they no longer exist!"))
    return
  if club.matchPhase == noMatch: world.fillUpTeam(team)
  try: backstage.showSquad(team)
  finally:
    if world.game.clubs[team].matchPhase == noMatch: world.sendGuestsAway(team)

proc showManager*(backstage: OwnBackstage; manager: ManagerId; kept: set[Bug] = {}) =
  ## Show what a manager has done.
  let world = backstage.world
  backstage.display.showManagerCareer(world.game, manager, world.managerNotes[manager],
                                      writesWrongPlaces = wrongPlaceEndings in kept)

method open(backstage: OwnBackstage; page: TeamPage; team: ClubId) =
  case page
  of squadOf: backstage.doors.openSquad(team)

method openRules(backstage: OwnBackstage; fixture: Fixture) =
  let rules = backstage.world.game.describeRules(fixture.competition, fixture.round)
  backstage.display.tell(Message(competition: some(fixture.competition), title: "Match Rules",
                                 text: rules))

method openCurrentReport(backstage: OwnBackstage; title: string) =
  let world = backstage.world
  let ground = world.game.clubs[world.current.match.venue]
  backstage.doors.showOnPhoto(@(ground.groundPhotos), proc () =
    backstage.display.showReport(backstage, title))

proc showReport*(backstage: OwnBackstage; report: MatchReport) =
  ## The page tells of the current match, so another one is in its place meanwhile.
  let world = backstage.world
  let current = world.current
  world.current = CurrentMatch(match: report.match, names: report.names)
  try: backstage.openCurrentReport("")
  finally: world.current = current
