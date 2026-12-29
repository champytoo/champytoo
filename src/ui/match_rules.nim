## The rules of a match in words.

import ../sim/games
import ../sim/competitions/competition_ranks
import languages, wording

const
  # What may be the case at the end, and what is done then.
  levelAfterNinety = english"If the scores are level after ninety minutes"
  aggregateLevelAfterNinety = english"If the aggregate scores are level after ninety minutes"
  stillLevel = english"If the scores are still level after extra time"
  sameAwayGoals = english"If both teams have the same away goals"
  allStillLevel =
    english"If the aggregate scores and away goals are still level after extra time"
  aggregateStillLevel = english"if the aggregrate scores are still level after extra time"
  replayed = english"the match will be replayed"
  onPenalties = english"the match will be decided on penalties"
  onAwayGoals = english"the match will be decided on away goals"
  inExtraTime = english"extra time will be played"
  inSuddenDeath = english"sudden death extra time will be played"
  newParagraph = " > >"

func describeSubstitutes(competition: Competition): string =
  let named = spell(competition.substitutes)
  if competition.substitutes == competition.mostSubstitutions:
    tr("A maximum of {number} substitutes may be named, all of which may be used during the match.",
       number = named)
  else:
    tr("A maximum of {number} substitutes may be named, {used} of which may be used during the " &
       "match.", number = named, used = spell(competition.mostSubstitutions))

func describeForeigners(game: Game; competition: Competition): string =
  ## How many of them a team may have.
  let number = spell(competition.foreigners)
  if competition.foreigners == anyForeigners:
    if game.hasForeignerRule:
      tr("There are no restrictions on the number of non-EC players that may be named in the " &
         "match day squad.")
    else: tr("There are no restrictions on the number of foreign players that may be named in " &
             "the match day squad.")
  elif game.hasForeignerRule:
    tr("A maximum of {number} non-EC players may be named in the match day squad.", number = number)
  else:
    tr("A maximum of {number} non-assimilated and {assimilated} assimilated foreign players may " &
       "be named in the match day squad.", number = number,
       assimilated = spell(competition.assimilated))

func describeSquad(game: Game; competition: Competition): string =
  ## How many substitutes and foreigners a team may have.
  result = competition.describeSubstitutes
  if competition.kind != international: result.add " " & game.describeForeigners(competition)

func describePoints(competition: Competition): string =
  ## The rules of a match that counts for a table.
  let points = spell(competition.pointsPerWin)
  if competition.countsDifference:
    tr("The match will be played over ninety minutes, with {points} points awarded for a win, " &
       "and one for a draw, and goal difference used to separate teams on equal points.",
       points = points)
  else:
    tr("The match will be played over ninety minutes, with {points} points awarded for a win, " &
       "and one for a draw, and goals scored used to separate teams on equal points.",
       points = points)

func describeDecider(game: Game; id: CompetitionId; number: int; level: Text): string =
  ## How a winner is found. `level` is what it takes to need more than ninety minutes.
  func joined(pairs: varargs[(Text, Text)]): string =
    result = ""
    for i, (condition, consequence) in pairs:
      if i > 0: result.add " "
      result.add tr("{condition}, {consequence}.", condition = condition.tr,
                    consequence = consequence.tr)
  case game.round(id, number).afterDraw
  of noDecider:
    if game.isInTable(id, number): game.competitions[id].describePoints
    else: tr"The match will be played over ninety minutes."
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
  let level = if hasLegs: aggregateLevelAfterNinety else: levelAfterNinety
  result = game.describeSquad(game.competitions[id]) & newParagraph
  var number = round
  if game.round(id, number).leg == firstLeg: result.add tr"This is a first leg match;" & " "
  result.add game.describeDecider(id, number, level)
  while game.round(id, number).leg == firstLeg:
    inc number
    result.add " >" & tr"For the second leg;" & " " & game.describeDecider(id, number, level)
