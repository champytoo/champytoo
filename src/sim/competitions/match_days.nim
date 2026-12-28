## Finding the day for a match.

import std/options
import ../[games, teams]
import clashes, competition_ranks, fixtures

type
  DayRequest* = object
    proposal*: Proposal
    start*: Date ## the best day
    limit*: Option[Date] ## the match has to be before this day
    direction*: Direction ## where to look for other days
    isPostponed*: bool ## it has been arranged before, for a day that is no longer free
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
  if game.isPlayoff(request.proposal.competition, 0): return false
  for team in request.proposal.teams:
    if not game.isNational(team) and game.isPlayed(team) and
        leagueDays(date, game.clubs[team].division.get) == restDay: return true
  false

func isChristmas(date: Date): bool = date.month == 12 and date.day in 24 .. 25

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
