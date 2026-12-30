## How well everybody played, from 1 to 10, and who was the man of the match.

import std/options
import ../[bugs, players]
import contests

type Grading = object
  ## What the actions of a player are measured by.
  base: int ## what somebody gets for failing always, in percent; more if his team was on top
  least: int ## how many actions it takes to be judged by them alone

const
  neutral = 60 ## the quality of somebody who had nothing to do
  usualBonus = 30 ## for actions that he did not have to do
  weights: array[passes .. otherWork, int] = [42, 0, 65, 0, 40, 0, 65, 0, 0, 0, 52]
    ## how much more a success is worth than a failure
  judgedDeeds = [passes, tackles, headers, clearances, otherWork]
  keyDeeds = [ # with what all of them together are worth, and one at most
    (key: keyPasses, usual: passes, worth: 4000, most: 200),
    (keyTackles, tackles, 10300, 515), (keyHeaders, headers, 3000, 150),
    (keyClearances, clearances, 10300, 515)]
  mostExtra = 4000
  # What else counts, in thousandths of a rating.
  usualPoints = 5000 ## for somebody who did nothing
  (goalWorth, assistWorth, dribbleWorth) = (430, 150, 100)
  (onTargetWorth, shotCost) = (340, 170) ## for a shot on target, and against each shot
  (saveWorth, goalAgainstCost, mostAgainst) = (350, 850, 2700)
  (moreForAll, lessForGoalkeepers) = (450, 500)
  # A goalkeeper who has little to do gets something for each shot that he did not have to save. All
  # goalkeepers get as much less as that is worth on average.
  enoughShots = 4 ## on target
  worthOfMissing = 400
  averageForMissing = 470
  leastMinutes = 60 ## for the man of the match
  hatTrick = 3

func findGrading(contest: Contest; side: MatchSide; player: Player; minutes: int): Grading =
  ## A goalkeeper has less to do, and does not gain from a team that is on top.
  func pressure(team: MatchTeam): int = 10 * team.goals + team.shotsOnTarget + team.shotsOffTarget
  let advantage = contest.team(side).pressure - contest.team(side.other).pressure
  let isKeeper = player.canKeepGoal
  Grading(base: if isKeeper: 20 else: clamp(3 * advantage div 20 + 20, 5, 35) + 10,
          least: max(minutes div 4, 5) * (if isKeeper: 2 else: 1))

func findQuality(tally: Tally; weight: int; grading: Grading): int =
  ## How well he did one kind of thing, in percent.
  result = if tally.tried == 0: neutral
           else: grading.base + weight * tally.done div tally.tried
  if tally.tried <= grading.least:
    let missing = grading.least - tally.tried
    result = (tally.tried * result + missing * (grading.base + usualBonus)) div grading.least

func judgeUsual(appearance: Appearance; grading: Grading): int =
  ## What all a player tried is worth on average.
  var count, sum = 0
  for deed in judgedDeeds:
    let tally = appearance.tallies[deed]
    count += tally.tried
    sum += tally.tried * tally.findQuality(weights[deed], grading)
  if count == 0: usualPoints else: 100 * sum div count

func judgeExtra(appearance: Appearance): int =
  ## What stands out: chances made and prevented, goals, and what a goalkeeper held or let in.
  template tallies: untyped = appearance.tallies
  for (key, usual, worth, most) in keyDeeds:
    result += tallies[key].done * min(worth div (tallies[key].tried + tallies[usual].tried + 1),
                                      most)
  result += assistWorth * appearance.assists + dribbleWorth * appearance.dribbles +
    goalWorth * appearance.goals + onTargetWorth * tallies[shots].done -
    shotCost * tallies[shots].tried + saveWorth * tallies[saves].done
  result -= min(goalAgainstCost * max(0, tallies[saves].tried - tallies[saves].done), mostAgainst)
  result = clamp(result, -mostExtra, mostExtra)

func judgeQuiet(contest: Contest; side: MatchSide): int =
  ## What a goalkeeper gets for a quiet match. In the original it is nothing, so the one of a good
  ## team has poor ratings, and improves less than others from year to year. If busy matches did not
  ## count for less in return, all goalkeepers would get better than they should.
  if idleKeepers in contest.kept: return 0
  let missing = max(0, enoughShots - contest.team(side.other).shotsOnTarget)
  worthOfMissing * missing - averageForMissing

func rate(contest: var Contest; side: MatchSide; shirt: int) =
  template appearance: untyped = contest.team(side).appearances[shirt]
  template player: untyped = contest.wearerOf(side, shirt)
  let grading = contest.findGrading(side, player, contest.match.minutesPlayed(appearance))
  appearance.ratingPoints = appearance.judgeUsual(grading) + appearance.judgeExtra +
    moreForAll
  if player.canKeepGoal:
    appearance.ratingPoints += contest.judgeQuiet(side) - lessForGoalkeepers
  appearance.rating = clamp((appearance.ratingPoints + 500) div 1000, 1, 10)

func isRatedNow(contest: Contest; appearance: Appearance): bool =
  case appearance.status
  of onBench: false
  of replaced, carriedOff, sentOff, injured:
    watchedMatchesDiffer notin contest.kept or appearance.ratingPoints == 0
  of playing, cameOn: true

func isBetter(appearance, best: Appearance): bool =
  ## Between two with the same rating somebody with three goals wins.
  let hasSameRating = appearance.rating == best.rating
  if appearance.ratingPoints > best.ratingPoints:
    not (hasSameRating and appearance.goals < hatTrick and best.goals >= hatTrick)
  else: hasSameRating and appearance.goals >= hatTrick and best.goals < hatTrick

func countForStanding(contest: Contest; side: MatchSide; shirt: int): int =
  ## What somebody adds to how good a team was, for the minutes that he played.
  template player: untyped = contest.wearerOf(side, shirt)
  let reputation = if player.isMadeUp: contest.clubOf(side).standing else: player.reputation
  let minutes = contest.match.minutesPlayed(contest.team(side).appearances[shirt])
  minutes * reputation div max(90, contest.match.minute)

func rateTeam(contest: var Contest; side: MatchSide; isFinal: bool; best: var Option[Appearance]) =
  var standing = 0
  for shirt in 1 .. contest.lastShirt:
    template appearance: untyped = contest.team(side).appearances[shirt]
    appearance.wearer = contest.clubOf(side).shirts[shirt].wearer
    if appearance.wearer.isNone: continue
    template player: untyped = contest.wearerOf(side, shirt)
    if contest.isRatedNow(appearance):
      if isFinal: standing += contest.countForStanding(side, shirt)
      contest.rate(side, shirt)
    appearance.fitness = player.fitness
    appearance.condition = player.condition
    if (best.isNone or appearance.isBetter(best.get)) and appearance.redCard == 0 and
        contest.match.minutesPlayed(appearance) >= leastMinutes:
      best = some(appearance)
      contest.match.bestTeam = contest.team(side).club
      contest.match.bestShirt = if isFinal: shirt else: -shirt # it can still change
    if shirt == contest.clubOf(side).captain: contest.team(side).shownCaptain = shirt
  if isFinal: contest.team(side).standing = standing div lineupSize

func rateEverybody*(contest: var Contest; isFinal: bool) =
  ## Rate the players of both teams as of now. At the end it is also known how good the teams were.
  var best: Option[Appearance]
  contest.match.bestTeam = none(ClubId)
  for side in MatchSide: contest.rateTeam(side, isFinal, best)
