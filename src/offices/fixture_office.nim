## The calendar of the season: what is needed to arrange a match, and the pages that this leads to.

import ../mode/[page_turning, team_choice]
import ../sim/[fixtures, games, matches, team_kinds, teams]
import ../ui/[display, draw_page, list_pages, page]
import ../world/[annals, bookkeeping, calendars, worlds]
import doors
export annals, calendars, doors, fixtures, games, matches

type FixtureOffice* = ref object
  world*: World
  display: Display
  doors*: Doors
  fixturesOn*: FixturesOn ## the matches of a day, with their teams as they are now
  leagueDays*: LeagueDays

proc newFixtureOffice*(world: World; display: Display; doors: Doors): FixtureOffice =
  FixtureOffice(world: world, display: display, doors: doors, fixturesOn: world.fixturesOn,
                leagueDays: world.leagueDays)

template game*(office: FixtureOffice): untyped = office.world.game

template random*(office: FixtureOffice): untyped = office.world.random

proc showDraw*(office: FixtureOffice; competition: CompetitionId) =
  ## Show all matches that were drawn for a round.
  let (world, display) = (office.world, office.display)
  let ties = world.campaigns[competition].ties
  display.browse(ties.len.countPages, proc (pages: Pages): Page =
    drawPage(display.lettering, world.game, competition, ties, pages))

func listOwnTeams*(office: FixtureOffice): seq[ClubId] =
  ## The teams of all who play.
  result = @[]
  for team in office.game.clubs.ids:
    if office.game.isLedByHuman(team): result.add team

func findPlace*(office: FixtureOffice; team: ClubId; competition: CompetitionId):
    Option[tuple[group, place: int]] =
  ## Where a team is in the table of a league or of a group, both from 0.
  office.world.campaigns[competition].findPlace(team)

func isInRound*(office: FixtureOffice; team: ClubId; competition: CompetitionId): bool =
  ## Is the team still in a cup, or in a division?
  office.world.campaigns[competition].hasInRound(team, office.game.competitions[competition])

proc chooseOpponent*(office: FixtureOffice; team: ClubId): Option[ClubId] =
  ## Let the player choose whom a team shall play in a friendly match; none if they choose none.
  office.display.chooseTeam(office.game, TeamRequest(
    kind: representedTeams, limit: if office.game.isNational(team): onlyNational else: onlyClubs,
    excluded: some(team))).team
