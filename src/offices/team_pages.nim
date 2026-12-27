## The pages of teams, players and managers, and those that they lead to.

import std/options
import ../mode/[backstage, manager_career, manager_menu, match_report, player, squad, tactics,
    team_choice, transfers]
import ../sim/[bugs, games, matches, team_kinds]
import ../ui/[display, ground_photos, match_rules, notices]
from ../ui/player import PlayerAction
import ../world/guests
import ../world/worlds except Desk
import doors, own_backstage

proc showTeam*(backstage: OwnBackstage; team: ClubId) =
  ## Show the page of a team. One that is not in a match now has a full squad meanwhile.
  let world = backstage.world
  let club = world.game.clubs[team]
  if club.continent == some(defunct):
    backstage.display.tell(Message(heading: club.englishLongName,
                                   text: "No details are available since they no longer exist!"))
    return
  if club.matchPhase == noMatch: world.fillUpTeam(team)
  try: backstage.display.showSquad(backstage, team)
  finally:
    if world.game.clubs[team].matchPhase == noMatch: world.sendGuestsAway(team)

proc showPlayer*(backstage: OwnBackstage; player: PlayerId; kept: set[Bug] = {}) =
  backstage.display.showPlayer(backstage, player, hidesWorstMood = namelessMood in kept,
                               hasEmptyPage = emptyCareerPage in kept)

proc showManager*(backstage: OwnBackstage; manager: ManagerId; kept: set[Bug] = {}) =
  ## Show what a manager has done.
  let world = backstage.world
  backstage.display.showManagerCareer(world.game, manager, world.managerNotes[manager],
                                      writesWrongPlaces = wrongPlaceEndings in kept)

proc applyForJob(backstage: OwnBackstage; team: ClubId) =
  ## Let one of the people who play ask the team for the job of its manager.
  let (world, display) = (backstage.world, backstage.display)
  if world.game.humans.len == 0:
    display.tell(needsManager)
    return
  let person = display.chooseManager(world.game)
  if person.isSome: backstage.doors.applyForJob(person.get, team)

proc bid(backstage: OwnBackstage; player: PlayerId) =
  ## Let another club that a person leads make an offer for a player.
  let game {.cursor.} = backstage.world.game
  let request = TeamRequest(kind: humanTeams, limit: onlyClubs, excluded: game.players[player].club)
  let choice = backstage.display.chooseTeam(game, request)
  if choice.team.isSome: backstage.doors.decideAboutOther(player, choice.team.get)

method open(backstage: OwnBackstage; action: PlayerAction; player: PlayerId) =
  case action
  of manage: backstage.doors.decideAboutOwn(player)
  of buy: backstage.bid(player)
  of callUp: backstage.doors.callUp(player)

method open(backstage: OwnBackstage; page: TeamPage; team: ClubId) =
  let (world, display, doors) = (backstage.world, backstage.display, backstage.doors)
  case page
  of squadOf: doors.openSquad(team)
  of generalInfoOf: doors.openClubInfo(team)
  of transfersOf: display.showTeamTransfers(world.game, world.transfers, team)
  of tacticsOf: display.showTactics(backstage, TacticsRequest(team: team))
  of fixturesOf: doors.openFixtures(team)
  of printoutOf: discard # nobody has a printer like that any more
  of applicationTo: backstage.applyForJob(team)

method openCompetition(backstage: OwnBackstage; competition: CompetitionId) =
  backstage.doors.openCompetition(competition)

method openTable(backstage: OwnBackstage; competition: CompetitionId; team: ClubId) =
  backstage.doors.openTable(competition, some(team))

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

method openReport(backstage: OwnBackstage; report: int) =
  backstage.showReport(backstage.world.reports[report - 1])
