## Arranging matches: finding a day and a ground, telling the player, and moving what is in the way.

import std/options
import ../sim/[clashes, grounds, home_grounds, match_days, teams]
import ../ui/[display, match_news]
import fixture_office, news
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

proc chooseGround(office: FixtureOffice; proposal: Proposal; date: Date;
                  ground: Option[ClubId]): ClubId =
  ## Decide where a match is.
  let isMoved = office.game.movesFromHome(proposal)
  if isMoved: office.moveRound(proposal.competition, proposal.round, proposal.teams[homeSide])
  if ground.isSome: return ground.get
  var taken: seq[ClubId]
  if office.game.round(proposal.competition, proposal.round).groundRule in drawnGrounds:
    office.refreshGrounds
    for other in office.fixturesOn(date, none(ClubId)): taken.add other.ground
  var random = office.readRandom
  result = office.game.chooseGround(proposal, isMoved, taken, random)
  office.storeRandom(random)

proc rewardTeams(office: FixtureOffice; fixture: Fixture) =
  ## Note that both teams have come to a round of a cup, and pay them for it, unless they were there
  ## before, such as for the first leg.
  let (id, number) = (fixture.competition, fixture.round)
  if office.game.competitions[id].kind == league: return
  let round = office.game.round(id, number)
  let stage = round.baseStage
  let before = office.readProgress(fixture.teams[homeSide], id)
  if before.season.isSome and before.round.baseStage == stage: return
  if office.game.competitions[id].prize != 0 and stage > firstRound:
    for team in fixture.teams: office.payPrize(team, id, number)
  let progress = Progress(season: some(office.game.season), round: round)
  for team in fixture.teams: office.storeProgress(team, id, progress)

proc book*(office: FixtureOffice; proposal: Proposal; date: Date;
           ground = none(ClubId)): Fixture {.discardable.} =
  ## Put a match into the calendar.
  office.refresh(proposal.teams)
  let ground = office.chooseGround(proposal, date, ground)
  office.refresh([ground])
  result = Fixture(date: date, competition: proposal.competition, round: proposal.round,
                   teams: proposal.teams, ground: ground)
  if not office.game.isAtHome(proposal.teams[homeSide], ground) and
      office.game.isAtHome(proposal.teams[awaySide], ground):
    swap(result.teams[homeSide], result.teams[awaySide])
  office.addFixture(result)
  office.rewardTeams(result)
  let last = office.game.competitions[proposal.competition].lastMatch
  if last.isNone or last.get < date: office.noteLastMatch(proposal.competition, date)

proc arrange*(office: FixtureOffice; display: Display; wish: Arrangement) {.gcsafe.}

proc moveAway(office: FixtureOffice; display: Display; other: Fixture; reason: string) =
  ## Find another day for a match that had to make way. A friendly one is just called off.
  office.refresh(other.teams)
  template game: untyped = office.game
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
  office.arrange(display, wish)

proc isStillThere(office: FixtureOffice; fixture: Fixture): Option[Fixture] =
  ## The match as it is in the calendar now, where its place may be another one.
  for other in office.fixturesOn(fixture.date, none(ClubId)):
    if other.teams == fixture.teams and other.competition == fixture.competition and
        other.round == fixture.round: return some(other)
  none(Fixture)

proc findLimit(game: Game; competition: CompetitionId; round: int): Option[Date] =
  ## The day before which a round has to be over: the one before a later round, or none.
  let limit = game.round(competition, round).limit
  if limit > 0 and game.round(competition, limit).date.isSome:
    some(game.round(competition, limit).date.get.dayBefore)
  else: none(Date)

proc arrangeOne(office: FixtureOffice; display: Display; wish: Arrangement): DayFound =
  ## Arrange one leg.
  let limit = if wish.limit.isSome: wish.limit
              else: office.game.findLimit(wish.proposal.competition, wish.proposal.round)
  let request = DayRequest(proposal: wish.proposal, start: wish.start, limit: limit,
                           direction: wish.direction, isPostponed: wish.reason != "")
  let found = request.findDay(office.game, office.fixturesOn, office.leagueDays)
  if found.isNone: raise newException(ValueError, "there is no day for a match")
  result = found.get
  var fixture = office.book(wish.proposal, result.date, wish.ground)
  fixture.place = office.fixturesOn(result.date, none(ClubId)).high
  var told = fixture
  told.teams = wish.proposal.teams
  display.tell(office, fixture.competition, office.game.tellAboutMatch(told, wish.reason))
  fixture.isAnnounced = true
  office.changeFixture(fixture)

proc arrange*(office: FixtureOffice; display: Display; wish: Arrangement) =
  ## Put a match into the calendar, and the second leg too if it is a first one. Less important ones
  ## that are in the way are moved.
  let id = wish.proposal.competition
  office.refresh(wish.proposal.teams)
  for team in wish.proposal.teams:
    if not office.game.isReal(team):
      raise newException(ValueError, "no such team plays in " & office.game.competitions[id].name)
  var next = wish
  if next.start.isSameDayOfYear(office.game.today.get):
    next.start = next.start.daysLater(if wish.direction == forward: 1 else: -1)
  var displaced: seq[Fixture]
  var day = office.arrangeOne(display, next)
  displaced.add day.displaced
  while office.game.round(id, next.proposal.round).leg == firstLeg:
    inc next.proposal.round
    swap(next.proposal.teams[homeSide], next.proposal.teams[awaySide])
    next.start = office.game.round(id, next.proposal.round).date.get
    (next.limit, next.ground) = (none(Date), none(ClubId))
    day = office.arrangeOne(display, next)
    displaced.add day.displaced
  let cause = Fixture(date: day.date, competition: id, round: next.proposal.round,
                      teams: next.proposal.teams)
  let reason = office.game.explainClash(cause)
  while displaced.len > 0:
    let other = office.isStillThere(displaced.pop)
    if other.isSome:
      office.removeFixture(other.get)
      office.moveAway(display, other.get, reason)
