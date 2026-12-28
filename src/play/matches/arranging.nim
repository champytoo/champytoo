## Arranging matches: finding a day and a ground, telling the player, and moving what is in the way.

import std/options
import ../../sim/teams
import ../../sim/clubs/home_grounds
import ../../sim/competitions/[clashes, match_days]
import ../../sim/matches/grounds
import ../../ui/[display, match_news]
import match_messages, match_planner
export clashes, match_days

type Arrangement* = object
  ## A match that somebody wants to have.
  proposal*: Proposal
  ground*: Option[ClubId] ## whose it is played on, if somebody has decided that already
  start*: Date ## the best day for it
  limit*: Option[Date] ## it has to be before this day; if none is given, the round may have one
  direction*: Direction ## where to look if that day is taken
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

proc arrange*(planner: MatchPlanner; display: Display; wish: Arrangement) {.gcsafe.}

proc moveAway(planner: MatchPlanner; display: Display; other: Fixture; reason: string) =
  ## Find another day for a match that had to make way. A friendly one is just called off.
  template game: untyped = planner.game
  let id = other.competition
  let proposal = Proposal(competition: id, round: other.round, teams: other.teams)
  var wish = Arrangement(proposal: proposal, start: other.date, reason: reason)
  if id in game.friendlies:
    display.tell(id, game.tellAboutCancelled(other, reason))
    return
  if game.competitions[id].kind == league:
    if other.date.month in leagueBreak:
      wish.start = game.competitions[id].ends.get
      wish.limit = game.today
      wish.direction = backward
    else:
      wish.start = other.date.daysLater(week)
      wish.limit = game.competitions[id].ends
  planner.arrange(display, wish)

proc isStillThere(planner: MatchPlanner; fixture: Fixture): Option[Fixture] =
  ## The match as it is in the calendar now, where its place may be another one.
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

proc arrangeOne(planner: MatchPlanner; display: Display; wish: Arrangement): DayFound =
  ## Arrange one leg.
  let limit = if wish.limit.isSome: wish.limit
              else: planner.game.findLimit(wish.proposal.competition, wish.proposal.round)
  let request = DayRequest(proposal: wish.proposal, start: wish.start, limit: limit,
                           direction: wish.direction, isPostponed: wish.reason != "")
  let found = request.findDay(planner.game, planner.fixturesOn, planner.leagueDays)
  if found.isNone: raise newException(ValueError, "there is no day for a match")
  result = found.get
  var fixture = planner.book(wish.proposal, result.date, wish.ground)
  fixture.place = planner.fixturesOn(result.date, none(ClubId)).high
  var told = fixture
  told.teams = wish.proposal.teams
  display.tell(planner, fixture.competition, planner.game.tellAboutMatch(told, wish.reason))
  fixture.isAnnounced = true
  planner.world.calendar.change(fixture)

proc arrange*(planner: MatchPlanner; display: Display; wish: Arrangement) =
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
  var day = planner.arrangeOne(display, next)
  displaced.add day.displaced
  while planner.game.round(id, next.proposal.round).leg == firstLeg:
    inc next.proposal.round
    swap(next.proposal.teams[homeSide], next.proposal.teams[awaySide])
    next.start = planner.game.round(id, next.proposal.round).date.get
    (next.limit, next.ground) = (none(Date), none(ClubId))
    day = planner.arrangeOne(display, next)
    displaced.add day.displaced
  let cause = Fixture(date: day.date, competition: id, round: next.proposal.round,
                      teams: next.proposal.teams)
  let reason = planner.game.explainClash(cause)
  while displaced.len > 0:
    let other = planner.isStillThere(displaced.pop)
    if other.isSome:
      planner.world.calendar.remove(other.get.date, other.get.place)
      planner.moveAway(display, other.get, reason)
