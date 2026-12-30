## Finding a day for a match, and the order of the matches of a day.

import std/[algorithm, options]
import ../[games, teams]
import ../clubs/neighbors
import ../matches/matches
import competition_ranks, fixtures

# --- Clashes ---
# What stands in the way of a match on a day: other matches of the same teams, or in the same town.

type
  Proposal* = object
    ## A match for which a day is wanted.
    competition*: CompetitionId
    round*: int
    teams*: array[MatchSide, ClubId]
  Patience* = enum
    ## What is asked of a day. If no day is that good, less has to do.
    wantsRest ## none of the teams plays the day before or after, and the town has no other match
    wantsFreeTeams ## none of the teams plays on that day
    takesAnything
  Clash* = enum
    noClash, sameTeams, sameTown

const drawingStanding = 100 ## a club as good as that draws crowds

func attractsCrowds(game: Game; club: ClubId): bool =
  not game.clubs[club].isReserveTeam and game.clubs[club].standing >= drawingStanding

func fillsTown(game: Game; proposal: Proposal; other: Fixture): bool =
  ## Would two large crowds be in the same town?
  let (home, otherHome) = (proposal.teams[homeSide], other.teams[homeSide])
  game.isNeighbor(otherHome, home) and game.isAtHome(otherHome, other.ground) and
    game.attractsCrowds(home) and game.attractsCrowds(otherHome) and
    0 in [game.findTier(home), game.findTier(otherHome)]

func isAwayWithCountry(game: Game; proposal: Proposal; other: Fixture): bool =
  ## Would the countries play for the World Cup while clubs of theirs play in a good division?
  if proposal.competition != game.famous[worldCupPlayoffs] or
      game.clubs[other.teams[homeSide]].isUnder21: return false
  var isLowMatch = true
  for team in other.teams:
    if game.findTier(team) == 0: isLowMatch = false
  if isLowMatch: return false
  for team in other.teams:
    if game.clubs[team].nation.isSome and game.clubs[team].nation.get in proposal.teams: return true
  false

func findClash(game: Game; proposal: Proposal; other: Fixture; daysApart: int;
                patience: Patience): Clash =
  ## Why a match cannot be, because of another one so many days away.
  let isTooNear = case patience
    of wantsRest: true
    of wantsFreeTeams: daysApart == 0
    of takesAnything: false
  if isTooNear:
    for team in other.teams:
      if team in proposal.teams: return sameTeams
  if daysApart == 0 and patience == wantsRest and
      game.round(proposal.competition, proposal.round).groundRule == onOwnGround and
      (game.sharesGround(other.ground, proposal.teams[homeSide]) or
       game.fillsTown(proposal, other)): return sameTown
  if game.isAwayWithCountry(proposal, other): return sameTeams
  noClash

func outranks(game: Game; one, other: CompetitionId): bool =
  ## Does a match of one competition push away one of the other?
  game.competitions[one].kind > game.competitions[other].kind or
    one notin game.friendlies and other in game.friendlies

# --- Match days ---
# Finding the day for a match.

type
  DayRequest* = object
    proposal*: Proposal
    start*: Date ## the best day
    limit*: Option[Date] ## the match has to be before this day
    direction*: SearchDirection ## where to look for other days
    isPostponed*: bool ## it has been arranged before, for a day that is no longer free
    takesTitleForCup*: bool ## as the original does in Portugal, see `isPlayoff`
  DayFound* = object
    date*: Date
    displaced*: seq[Fixture] ## less important matches that need another day now
  Trial = object
    ## How a day is.
    isLimit: bool
    clash: Clash ## with a match that cannot be moved
    isFree: bool
    displaced: seq[Fixture]

const wantedDays = [wednesday, tuesday, monday, thursday, friday, saturday, sunday]

func hasLeaguePause(request: DayRequest; date: Date; game: Game; leagueDays: LeagueDays): bool =
  ## Does the division of one of the teams rest then? Playoffs do not care.
  if game.isPlayoff(request.proposal.competition, 0, request.takesTitleForCup): return false
  for team in request.proposal.teams:
    if not game.isNational(team) and game.isPlayed(team) and
        leagueDays(date, game.clubs[team].division.get) == restDay: return true
  false

func isLimit(request: DayRequest; date: Date; game: Game): bool =
  ## Nothing can be today, or when the next round begins.
  date.isSameDayOfYear(game.today.get) or
    request.limit.isSome and date.isSameDayOfYear(request.limit.get)

func tryDay(request: DayRequest; date: Date; patience: Patience; game: Game;
            fixturesOn: FixturesOn; leagueDays: LeagueDays): Trial =
  ## Look at all that could stand in the way of a match on a day.
  if request.isLimit(date, game): return Trial(isLimit: true)
  if request.hasLeaguePause(date, game, leagueDays) or date.isChristmas: return Trial(isFree: false)
  for daysApart in -1 .. 1:
    for other in fixturesOn(date.daysLater(daysApart), none(ClubId)):
      let clash = game.findClash(request.proposal, other, daysApart, patience)
      if clash == noClash: continue
      if not game.outranks(request.proposal.competition, other.competition):
        result.clash = clash
        return
      result.displaced.add other
  result.isFree = true

func tryAround(request: DayRequest; date: Date; patience: Patience; game: Game;
               fixturesOn: FixturesOn; leagueDays: LeagueDays): tuple[date: Date; trial: Trial] =
  ## Look at a day, and if only the town is taken then also at the one before or after.
  result = (date, request.tryDay(date, patience, game, fixturesOn, leagueDays))
  if result.trial.clash == sameTown:
    let other = if date.weekday in {wednesday, sunday}: date.dayBefore else: date.dayAfter
    result = (other, request.tryDay(other, patience, game, fixturesOn, leagueDays))

func findDay*(request: DayRequest; game: Game; fixturesOn: FixturesOn;
              leagueDays: LeagueDays): Option[DayFound] =
  ## The best day for a match: above all it should be a Wednesday that is close to the wanted day.
  ## None if there is no day at all.
  for patience in Patience:
    for weekday in wantedDays:
      var date = request.start
      while true:
        let isWanted = date == request.start and not request.isPostponed
        var isLast = request.isLimit(date, game)
        if isWanted or isLast or date.weekday == weekday:
          let (day, trial) = request.tryAround(date, patience, game, fixturesOn, leagueDays)
          if trial.isFree: return some(DayFound(date: day, displaced: trial.displaced))
          isLast = trial.isLimit
        if isLast: break
        date = if request.direction == forward: date.dayAfter else: date.dayBefore
  none(DayFound)

# --- Fixture order ---
# The order in which the matches of a day are listed.

type FindGroup = proc (team: ClubId; competition: CompetitionId): Option[int]
    {.noSideEffect, gcsafe.}
  ## The number of the table that a team is in.

func findSection(game: Game; fixture: Fixture; findGroup: FindGroup): int =
  ## What keeps matches of the same round apart: the division of a playoff, or the group of a cup.
  ## Leagues with groups, such as the Dutch playoffs for promotion, are not kept apart.
  let id = fixture.competition
  let home = fixture.teams[homeSide]
  if game.competitions[id].kind == league: 0
  elif game.isPlayoff(id, fixture.round) and game.competitions[id].kind == domesticCup:
    if game.clubs[home].division.isSome: int(game.clubs[home].division.get) else: -1
  elif game.isInTable(id, fixture.round): findGroup(home, id).get(-1)
  else: 0

func sortFixtures*(game: Game; fixtures: seq[Fixture]; findGroup: FindGroup): seq[int] =
  ## The places of the matches in their new order: by competition, round, group and name.
  type Key = tuple[competition, round, section: int; name: string]
  var keys: seq[tuple[key: Key; place: int]]
  for place, fixture in fixtures:
    keys.add ((int(fixture.competition), fixture.round, game.findSection(fixture, findGroup),
               game.clubs[fixture.teams[homeSide]].englishShortName), place)
  keys.sort
  result = @[]
  for entry in keys: result.add entry.place
