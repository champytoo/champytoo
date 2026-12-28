## The calendar of the season: what is needed to arrange a match, and the pages that this leads to.

import ../../sim/[games, teams]
import ../../sim/competitions/fixtures
import ../../sim/matches/matches
import ../../sim/teams/team_kinds
import ../../ui/[display, draw_page, list_pages, page]
import ../../world/[annals, bookkeeping, calendars, worlds]
import ../teams/team_choice
import ../[doors, page_turning]
export annals, calendars, doors, fixtures, games, matches

type MatchPlanner* = ref object
  world*: World
  display: Display
  doors*: Doors
  fixturesOn*: FixturesOn ## the matches of a day, with their teams as they are now
  leagueDays*: LeagueDays

proc newMatchPlanner*(world: World; display: Display; doors: Doors): MatchPlanner =
  MatchPlanner(world: world, display: display, doors: doors, fixturesOn: world.fixturesOn,
               leagueDays: world.leagueDays)

template game*(planner: MatchPlanner): untyped = planner.world.game

template random*(planner: MatchPlanner): untyped = planner.world.random

proc showDraw*(planner: MatchPlanner; competition: CompetitionId) =
  ## Show all matches that were drawn for a round.
  let (world, display) = (planner.world, planner.display)
  let ties = world.campaigns[competition].ties
  display.browse(ties.len.countPages, proc (pages: Pages): Page =
    drawPage(display.lettering, world.game, competition, ties, pages))

func listOwnTeams*(planner: MatchPlanner): seq[ClubId] =
  ## The teams of all who play.
  result = @[]
  for team in planner.game.clubs.ids:
    if planner.game.isLedByHuman(team): result.add team

func findPlace*(planner: MatchPlanner; team: ClubId; competition: CompetitionId):
    Option[tuple[group, place: int]] =
  ## Where a team is in the table of a league or of a group, both from 0.
  planner.world.campaigns[competition].findPlace(team)

func isInRound*(planner: MatchPlanner; team: ClubId; competition: CompetitionId): bool =
  ## Is the team still in a cup, or in a division?
  planner.world.campaigns[competition].hasInRound(team, planner.game.competitions[competition])

proc chooseOpponent*(planner: MatchPlanner; team: ClubId): Option[ClubId] =
  ## Let the player choose whom a team shall play in a friendly match; none if they choose none.
  planner.display.chooseTeam(planner.game, TeamRequest(
    kind: representedTeams, limit: if planner.game.isNational(team): onlyNational else: onlyClubs,
    excluded: some(team))).team
