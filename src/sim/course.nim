## The course of a match, from the first kick-off to the last whistle.

import std/options
import contests, match_plans, passages, pitch, shootouts

const
  passagesInMinute* = 6
  lastMinutes: array[firstHalf .. secondExtraTime, int] = [45, 90, 105, 120]
  fullCondition = 10000

func winner(contest: Contest): MatchSide =
  if contest.team(homeSide).goals > contest.team(awaySide).goals: homeSide else: awaySide

proc beginPart(contest: var Contest) =
  ## The teams come out. A computer manager had time to think.
  contest.match.pressure = 1
  if contest.isShown: contest.stage.beginPart(contest)
  let moment = case contest.match.period
               of firstHalf, shootout: none(Moment)
               of secondHalf: some(atHalfTime)
               of firstExtraTime: some(beforeExtraTime)
               of secondExtraTime: some(atExtraHalfTime)
  if moment.isSome:
    for side in MatchSide: contest.react(side, moment.get)
    inc contest.match.minute
  if contest.isShown: contest.stage.beginPlay(contest)

proc endMinute(contest: var Contest; last: int) =
  ## The clock goes on. There is a new minute unless the referee ends this part of the match.
  inc contest.match.minute
  if contest.match.minute > contest.match.injuryTime + last: return
  if contest.isShown: contest.stage.beginMinute(contest)
  contest.thinkAhead

proc playPart(contest: var Contest; ball: var Ball) =
  ## Play until the last whistle of a part of the match, or until a goal ends it.
  let last = lastMinutes[contest.match.period]
  contest.report(Event(kind: kickOffEvent, side: ball.side, given: kickOff))
  var passage = 0
  while true:
    contest.play(ball)
    if contest.isShown: contest.stage.wait(contest, passage)
    passage = (passage + 1) mod passagesInMinute
    if passage == 0: contest.endMinute(last)
    if contest.isOver:
      contest.report(Event(kind: wonBySuddenDeath, side: contest.winner))
      contest.match.period = secondExtraTime
      return
    if contest.match.minute > contest.match.injuryTime + last: return

func rest(contest: var Contest) =
  ## Half time gives everybody back half of what he has lost.
  for side in MatchSide:
    for shirt in contest.shirtsOnPitch(side):
      template condition: untyped = contest.wearerOf(side, shirt).condition
      condition = (condition + fullCondition) div 2

proc countAwayGoals(contest: var Contest): bool =
  ## Do the goals away from home decide between two teams that are level after both legs?
  let (atOther, here) = (contest.team(homeSide).firstLegGoals, contest.team(awaySide).goals)
  result = contest.match.isLevel and atOther != here
  if not result: return
  contest.report(Event(kind: wonByAwayGoals, side: if atOther > here: homeSide else: awaySide))
  contest.match.decision = if atOther > here: homeByAwayGoals else: awayByAwayGoals

proc needsExtraTime(contest: var Contest): bool =
  ## Is it a draw after 90 minutes that has to be played out?
  contest.match.isLevel and
    (contest.match.rules.afterDraw in {extraTimeAndReplay, extraTimeAndPenalties, suddenDeath,
                                       extraTimeAndAwayGoals} or
     contest.match.rules.afterDraw == awayGoalsAndExtraTime and not contest.countAwayGoals)

proc decide(contest: var Contest; byPenalties, byAwayGoals: set[AfterDraw]) =
  ## The match is over. Find the winner of a draw if the rules want one.
  let rule = contest.match.rules.afterDraw
  if not contest.match.isLevel: return
  if rule in byPenalties or rule in byAwayGoals and not contest.countAwayGoals: contest.shootOut

proc noteScores(contest: var Contest) =
  ## Remember how many goals there were at the end of this part.
  for team in contest.match.teams.mitems:
    case contest.match.period
    of firstHalf: team.score.halfTime = team.goals
    of secondHalf: team.score.fullTime = team.goals
    of secondExtraTime: team.score.extraTime = team.goals
    of firstExtraTime, shootout: discard

proc endPart(contest: var Contest): bool =
  ## End a part of the match. Returns whether there is another one.
  let period = contest.match.period
  case period
  of firstHalf: contest.report(Event(kind: halfEnded))
  of firstExtraTime: contest.report(Event(kind: extraHalfEnded))
  of secondExtraTime: contest.report(Event(kind: matchEnded))
  of secondHalf, shootout: discard # it depends on the goals
  if period != secondExtraTime: contest.match.injuryTime = 0
  contest.match.minute = lastMinutes[period]
  contest.noteScores
  result = case period
           of firstHalf, firstExtraTime: true
           of secondHalf: contest.needsExtraTime
           of secondExtraTime, shootout: false
  if result:
    if period == secondHalf: contest.report(Event(kind: normalTimeEnded))
    if contest.isShown: contest.stage.takeBreak(contest)
    if period == firstHalf: contest.rest
  elif period == secondHalf:
    contest.report(Event(kind: matchEnded))
    contest.decide({penaltyShootout}, {awayGoalsAndPenalties})
  else:
    contest.decide({extraTimeAndPenalties, suddenDeath},
                   {awayGoalsAndExtraTime, extraTimeAndAwayGoals})

proc playMatch*(contest: var Contest) =
  ## Play a match whose teams are chosen.
  for side in MatchSide: contest.clubOf(side).matchPhase = duringMatch
  contest.match.minute = 1
  contest.match.period = firstHalf
  contest.match.injuryTime = 0
  let first = MatchSide(contest.random.below(2))
  var ball = Ball(start: centerSpot)
  while true:
    contest.beginPart
    let kicksOff = if contest.match.period in {firstHalf, firstExtraTime}: first else: first.other
    ball = Ball(side: kicksOff, start: ball.start, isMarkerInGoal: ball.isMarkerInGoal,
                restart: kickOff)
    contest.playPart(ball)
    if not contest.endPart: break
    inc contest.match.period
  for side in MatchSide: contest.clubOf(side).matchPhase = beforeMatch
