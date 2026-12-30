## Arranging matches: the calendar, a day and a ground for each, and telling the player.

import std/options
import ../../sim/[bugs, games, teams]
import ../../sim/clubs/neighbors
import ../../sim/competitions/[fixtures, match_days]
import ../../sim/matches/[grounds, matches]
import ../../sim/teams/team_kinds
import ../../ui/[competition_info, display, languages, list_pages, match_news, page, page_parts]
import ../../world/[bookkeeping, worlds]
import ../doors
import ../menus/menus
import ../teams/team_pages

export worlds, doors, fixtures, games, matches
export bugs, match_days

# --- Match planner ---
# The calendar of the season: what is needed to arrange a match, and the pages that this leads to.

type MatchPlanner* = ref object
  world*: World
  display*: Display
  doors*: Doors
  fixturesOn*: FixturesOn ## the matches of a day, with their teams as they are now
  leagueDays*: LeagueDays
  kept*: set[Bug] ## of the original that stay

proc newMatchPlanner*(world: World; display: Display; doors: Doors;
                      kept: set[Bug] = {}): MatchPlanner =
  MatchPlanner(world: world, display: display, doors: doors, fixturesOn: world.fixturesOn,
               leagueDays: world.leagueDays, kept: kept)

template game*(planner: MatchPlanner): untyped = planner.world.game

template random*(planner: MatchPlanner): untyped = planner.world.random

proc showDraw*(planner: MatchPlanner; competition: CompetitionId) =
  ## Show all matches that were drawn for a round.
  let ties = planner.world.campaigns[competition].ties
  planner.display.browse(ties.len.countPages, proc (pages: Pages): Page =
    drawPage(planner.display.lettering, planner.game, competition, ties, pages))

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

# --- Match messages ---
# Telling the player about matches.

const
  drawButtonArea = area(0, 57, 101, 21)
  drawTarget = 2

func toMessage(news: MatchNews; competition: CompetitionId): Message =
  Message(competition: some(competition), title: news.title, text: news.text)

proc tell*(display: Display; competition: CompetitionId; news: Option[MatchNews]) =
  ## Show a message about a match, if there is one.
  if news.isSome: display.tell(news.get.toMessage(competition))

proc tellAboutDraw(planner: MatchPlanner; competition: CompetitionId; news: MatchNews) =
  ## Show a message from which one can look at the whole draw and come back.
  let display = planner.display
  var buttons = newPage(display.lettering)
  buttons.addBar(drawButtonArea, [barButton(some(drawTarget), @[tr"View Draw"], tiny)])
  while true:
    if display.askAbout(news.toMessage(competition), buttons) == doneTarget: return
    display.visit: planner.showDraw(competition)

proc tell*(planner: MatchPlanner; competition: CompetitionId; news: Option[MatchNews]) =
  ## Show a message about a match that may have been drawn, if there is one.
  if news.isNone: return
  if news.get.canSeeDraw: planner.tellAboutDraw(competition, news.get)
  else: planner.display.tell(competition, news)

# --- Arranging ---
# Arranging matches: finding a day and a ground, telling the player, and moving what is in the way.

type Arrangement* = object
  ## A match that somebody wants to have.
  proposal*: Proposal
  ground*: Option[ClubId] ## whose it is played on, if somebody has decided that already
  start*: Date ## the best day for it
  limit*: Option[Date] ## it has to be before this day; if none is given, the round may have one
  direction*: SearchDirection ## where to look if that day is taken
  reason*: string ## why it cannot be on the day that it had before, or empty for a new match

const
  leagueBreak = 4 .. 7 ## a league match from these months is moved to an earlier day
  week = 7
  drawnGrounds = {onNeutralGround, inNationalStadium, inHostCountry}

proc chooseGround(planner: MatchPlanner; proposal: Proposal; date: Date;
                  ground: Option[ClubId]): ClubId =
  ## Decide where a match is.
  let isMoved = planner.game.movesFromHome(proposal)
  if isMoved: planner.game.moveRound(proposal.competition, proposal.round, proposal.teams[homeSide])
  if ground.isSome: return ground.get
  var taken: seq[ClubId]
  if planner.game.round(proposal.competition, proposal.round).groundRule in drawnGrounds:
    for other in planner.fixturesOn(date, none(ClubId)): taken.add other.ground
  result = planner.game.chooseGround(proposal, isMoved, taken, planner.random)

proc rewardTeams(planner: MatchPlanner; fixture: Fixture) =
  ## Note that both teams have come to a round of a cup, and pay them for it, unless they were there
  ## before, such as for the first leg.
  let (id, number) = (fixture.competition, fixture.round)
  if planner.game.competitions[id].kind == league: return
  let round = planner.game.round(id, number)
  let stage = round.baseStage
  template seasonOf(team: ClubId): untyped = planner.world.clubAnnals[team].season
  let before = seasonOf(fixture.teams[homeSide]).progressIn(id)
  if before.season.isSome and before.round.baseStage == stage: return
  if planner.game.competitions[id].prize != 0 and stage > firstRound:
    for team in fixture.teams: planner.doors.payPrize(team, id, number)
  let progress = Progress(season: some(planner.game.season), round: round)
  for team in fixture.teams: seasonOf(team).note(id, progress)

proc book*(planner: MatchPlanner; proposal: Proposal; date: Date;
           ground = none(ClubId)): Fixture {.discardable.} =
  ## Put a match into the calendar.
  let ground = planner.chooseGround(proposal, date, ground)
  result = Fixture(date: date, competition: proposal.competition, round: proposal.round,
                   teams: proposal.teams, ground: ground)
  if not planner.game.isAtHome(proposal.teams[homeSide], ground) and
      planner.game.isAtHome(proposal.teams[awaySide], ground):
    swap(result.teams[homeSide], result.teams[awaySide])
  planner.world.calendar.add result
  planner.rewardTeams(result)
  template last: untyped = planner.game.competitions[proposal.competition].lastMatch
  if last.isNone or last.get < date: last = some(date)

proc arrange*(planner: MatchPlanner; wish: Arrangement) {.gcsafe.}

proc moveAway(planner: MatchPlanner; other: Fixture; reason: string) =
  ## Find another day for a match that had to make way. A friendly one is just called off.
  template game: untyped = planner.game
  let id = other.competition
  let proposal = Proposal(competition: id, round: other.round, teams: other.teams)
  var wish = Arrangement(proposal: proposal, start: other.date, reason: reason)
  if id in game.friendlies:
    planner.display.tell(id, game.tellAboutCancelled(other, reason))
    return
  if game.competitions[id].kind == league:
    if other.date.month in leagueBreak:
      wish.start = game.competitions[id].ends.get
      wish.limit = game.today
      wish.direction = backward
    else:
      wish.start = other.date.daysLater(week)
      wish.limit = game.competitions[id].ends
  planner.arrange(wish)

proc findAgain(planner: MatchPlanner; fixture: Fixture): Option[Fixture] =
  ## The match as it is in the calendar now, if it is still there. Its place may be another one.
  for other in planner.fixturesOn(fixture.date, none(ClubId)):
    if other.teams == fixture.teams and other.competition == fixture.competition and
        other.round == fixture.round: return some(other)
  none(Fixture)

proc findLimit(game: Game; competition: CompetitionId; round: int): Option[Date] =
  ## The day before which a round has to be over: the one before a later round, or none.
  let limit = game.round(competition, round).limit
  if limit > 0 and game.round(competition, limit).date.isSome:
    some(game.round(competition, limit).date.get.dayBefore)
  else: none(Date)

proc arrangeOne(planner: MatchPlanner; wish: Arrangement): DayFound =
  ## Arrange one leg.
  let limit = if wish.limit.isSome: wish.limit
              else: planner.game.findLimit(wish.proposal.competition, wish.proposal.round)
  let takesTitleForCup = portugueseTitleCup in planner.kept
  let request = DayRequest(proposal: wish.proposal, start: wish.start, limit: limit,
                           direction: wish.direction, isPostponed: wish.reason != "",
                           takesTitleForCup: takesTitleForCup)
  let found = request.findDay(planner.game, planner.fixturesOn, planner.leagueDays)
  if found.isNone: raise newException(ValueError, "there is no day for a match")
  result = found.get
  var fixture = planner.book(wish.proposal, result.date, wish.ground)
  fixture.place = planner.fixturesOn(result.date, none(ClubId)).high
  var told = fixture
  told.teams = wish.proposal.teams
  planner.tell(fixture.competition,
               planner.game.tellAboutMatch(told, wish.reason, takesTitleForCup))
  fixture.isAnnounced = true
  planner.world.calendar.change(fixture)

proc arrange*(planner: MatchPlanner; wish: Arrangement) =
  ## Put a match into the calendar, and the second leg too if it is a first one. Less important ones
  ## that are in the way are moved.
  let id = wish.proposal.competition
  for team in wish.proposal.teams:
    if not planner.game.isReal(team):
      raise newException(ValueError, "no such team plays in " & planner.game.competitions[id].name)
  var next = wish
  if next.start.isSameDayOfYear(planner.game.today.get):
    next.start = next.start.daysLater(if wish.direction == forward: 1 else: -1)
  var displaced: seq[Fixture]
  var day = planner.arrangeOne(next)
  displaced.add day.displaced
  while planner.game.round(id, next.proposal.round).leg == firstLeg:
    inc next.proposal.round
    swap(next.proposal.teams[homeSide], next.proposal.teams[awaySide])
    next.start = planner.game.round(id, next.proposal.round).date.get
    (next.limit, next.ground) = (none(Date), none(ClubId))
    day = planner.arrangeOne(next)
    displaced.add day.displaced
  let cause = Fixture(date: day.date, competition: id, round: next.proposal.round,
                      teams: next.proposal.teams)
  let reason = planner.game.explainClash(cause)
  while displaced.len > 0:
    let other = planner.findAgain(displaced.pop)
    if other.isSome:
      planner.world.calendar.remove(other.get.date, other.get.place)
      planner.moveAway(other.get, reason)
