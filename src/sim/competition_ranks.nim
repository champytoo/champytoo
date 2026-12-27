## How much competitions and their rounds count for the rules.

import std/options
import games, matches, teams

const
  majorCompetitions = {worldCup, worldCupQualifiers, europeanChampionship, europeanQualifiers,
    championsLeague, cupWinnersCup, uefaCup, englishPremier .. windscreenShield,
    scottishPremier .. scottishChallengeCup, germanFirst .. germanCup,
    frenchFirst .. frenchLeagueCup, italianFirst .. italianCup,
    italianChampionshipPlayoff, italianRelegationPlayoff, spanishFirst .. spanishCup,
    dutchFirst .. dutchCup, belgianFirst .. belgianCup, portugueseFirst .. portugueseCup}
  singleMatches = {charityShield, italianSuperCup, dutchSuperCup, belgianSuperCup, spanishSuperCup,
    portugueseOther}
  belowAll = 3

func isOneOf(game: Game; id: CompetitionId; wanted: set[FamousCompetition]): bool =
  for competition in wanted:
    if game.famous[competition] == id: return true

func isMajor*(game: Game; id: CompetitionId): bool = game.isOneOf(id, majorCompetitions)
  ## Is it one that people talk about? Those of countries whose leagues are not played have the
  ## number of the World Cup, which is one too.

func isFinal*(game: Game; id: CompetitionId; round: Round): bool =
  ## Does the match decide who wins the competition?
  round.isLast or game.competitions[id].kind == domesticCup and game.isOneOf(id, singleMatches)

func isGreatFinal*(game: Game; id: CompetitionId; round: Round): bool =
  game.isFinal(id, round) and game.isMajor(id)

func findTier*(game: Game; id: ClubId): int =
  ## How many divisions are above a club's; 3 for those below all that are played.
  if game.isBelowDivisions(id): return belowAll
  var division = game.clubs[id].division
  while division.isSome:
    division = game.competitions[division.get].divisionAbove
    if division.isSome: inc result
