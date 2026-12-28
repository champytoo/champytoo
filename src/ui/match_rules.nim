## The rules of a match in words.

import std/strutils
import ../sim/[competition_ranks, games]
import wording

const
  ninetyMinutes = "The match will be played over ninety minutes"
  stillLevel = "If the scores are still level after extra time"
  sameAwayGoals = "If both teams have the same away goals"
  allStillLevel =
    "If the aggregate scores and away goals are still level after extra time"
  aggregateStillLevel = "if the aggregrate scores are still level after extra time"
  replayed = "the match will be replayed"
  onPenalties = "the match will be decided on penalties"
  onAwayGoals = "the match will be decided on away goals"
  inExtraTime = "extra time will be played"
  inSuddenDeath = "sudden death extra time will be played"
  newParagraph = " > >"
  anyForeigners = 16 ## there may be as many as the team likes

func describeSquad(game: Game; competition: Competition): string =
  ## How many substitutes and foreigners a team may have.
  let used = if competition.substitutes == competition.mostSubstitutions: "all"
             else: spell(competition.mostSubstitutions)
  result = ("A maximum of $# substitutes may be named, $# of which may be used during the " &
            "match.") % [spell(competition.substitutes), used]
  if competition.kind == international: return
  result.add " "
  if competition.foreigners == anyForeigners:
    result.add "There are no restrictions on the number of " &
      (if game.hasForeignerRule: "non-EC" else: "foreign") &
      " players that may be named in the match day squad."
  elif game.hasForeignerRule:
    result.add "A maximum of " & spell(competition.foreigners) &
      " non-EC players may be named in the match day squad."
  else:
    result.add "A maximum of " & spell(competition.foreigners) & " non-assimilated and " &
      spell(competition.assimilated) &
      " assimilated foreign players may be named in the match day squad."

func describePoints(competition: Competition): string =
  let order = if competition.countsDifference: "goal difference" else: "goals scored"
  "with " & spell(competition.pointsPerWin) & " points awarded for a win, and one for a draw, " &
    "and " & order & " used to separate teams on equal points"

func describeDecider(game: Game; id: CompetitionId; number: int; level: string): string =
  ## How a winner is found. `level` is what it takes to need more than ninety minutes.
  proc joined(pairs: varargs[(string, string)]): string =
    result = ""
    for i, (condition, consequence) in pairs:
      result.add (if i > 0: " " else: "") & condition & ", " & consequence & "."
  case game.round(id, number).afterDraw
  of noDecider:
    if game.isInTable(id, number): joined((ninetyMinutes, game.competitions[id].describePoints))
    else: ninetyMinutes & "."
  of replay: joined((level, replayed))
  of penaltyShootout: joined((level, onPenalties))
  of extraTimeAndReplay: joined((level, inExtraTime), (stillLevel, replayed))
  of extraTimeAndPenalties: joined((level, inExtraTime), (stillLevel, onPenalties))
  of awayGoalsAndPenalties: joined((level, onAwayGoals), (sameAwayGoals, onPenalties))
  of awayGoalsAndExtraTime:
    joined((level, onAwayGoals), (sameAwayGoals, inExtraTime), (allStillLevel, onPenalties))
  of suddenDeath: joined((level, inSuddenDeath), (stillLevel, onPenalties))
  of extraTimeAndAwayGoals:
    joined((level, inExtraTime), (aggregateStillLevel, onAwayGoals), (sameAwayGoals, onPenalties))

func describeRules*(game: Game; id: CompetitionId; round: int): string =
  ## The rules of a match, and of the second leg if it is a first one.
  let hasLegs = game.round(id, round).leg in {firstLeg, secondLeg}
  let level = "If the " & (if hasLegs: "aggregate " else: "") &
    "scores are level after ninety minutes"
  result = game.describeSquad(game.competitions[id]) & newParagraph
  var number = round
  if game.round(id, number).leg == firstLeg: result.add "This is a first leg match; "
  result.add game.describeDecider(id, number, level)
  while game.round(id, number).leg == firstLeg:
    inc number
    result.add " >For the second leg; " & game.describeDecider(id, number, level)
