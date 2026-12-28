## What sets some competitions and rounds apart from the others.

import std/options
import ../[games, teams]

type CompetitionsOfCountries = array[Country, set[FamousCompetition]]

const
  topDivisions*: array[Country, FamousCompetition] = [
    england: englishPremier, scotland: scottishPremier, germany: germanFirst,
    france: frenchFirst, italy: italianFirst, spain: spanishFirst, netherlands: dutchFirst,
    belgium: belgianFirst, portugal: portugueseFirst]
  nationalCups*: array[Country, FamousCompetition] = [
    england: faCup, scotland: scottishCup, germany: germanCup, france: frenchCup,
    italy: italianCup, spain: spanishCup, netherlands: dutchCup, belgium: belgianCup,
    portugal: portugueseCup]
  superCups: CompetitionsOfCountries = [
    england: {charityShield}, scotland: {}, germany: {}, france: {}, italy: {italianSuperCup},
    spain: {spanishSuperCup}, netherlands: {dutchSuperCup}, belgium: {belgianSuperCup},
    portugal: {portugueseOther}]
  playoffs: CompetitionsOfCountries = [
    england: {englishPlayoffs}, scotland: {scottishPlayoffs}, germany: {}, france: {},
    italy: {italianChampionshipPlayoff, italianRelegationPlayoff}, spain: {},
    netherlands: {dutchPlayoffs}, belgium: {}, portugal: {}]
  drawnCups: CompetitionsOfCountries = [
    england: {faCup, englishLeagueCup}, scotland: {scottishCup, scottishLeagueCup},
    germany: {germanCup}, france: {frenchCup, frenchLeagueCup},
    italy: {italianCup, italianChampionshipPlayoff, italianRelegationPlayoff},
    spain: {spanishCup}, netherlands: {dutchCup}, belgium: {belgianCup}, portugal: {portugueseCup}]
  majorCompetitions = {worldCup, worldCupQualifiers, europeanChampionship, europeanQualifiers,
    championsLeague, cupWinnersCup, uefaCup, englishPremier .. windscreenShield,
    scottishPremier .. scottishChallengeCup, germanFirst .. germanCup,
    frenchFirst .. frenchLeagueCup, italianFirst .. italianCup,
    italianChampionshipPlayoff, italianRelegationPlayoff, spanishFirst .. spanishCup,
    dutchFirst .. dutchCup, belgianFirst .. belgianCup, portugueseFirst .. portugueseCup}
  greatCups = {faCup, worldCup, europeanChampionship, championsLeague}
  belowAll = 3

func isOneOf*(game: Game; id: CompetitionId; wanted: set[FamousCompetition]): bool =
  ## Is it one of these?
  for competition in wanted:
    if game.famous[competition] == id: return true
  false

func isOneOf(game: Game; id: CompetitionId; wanted: CompetitionsOfCountries): bool =
  ## Only competitions of countries whose leagues are played have a number of their own.
  for country, competitions in wanted:
    if game.leagues[country].isPlayed and game.isOneOf(id, competitions): return true
  false

func isDrawn*(game: Game; id: CompetitionId; forgetsDutch = false): bool =
  ## Is it a cup whose draws everybody can look at? The original forgot the one of the Netherlands.
  game.isOneOf(id, drawnCups) and not (forgetsDutch and id == game.famous[dutchCup])

func isMajor*(game: Game; id: CompetitionId): bool = game.isOneOf(id, majorCompetitions)
  ## Is it one that people talk about? Those of countries whose leagues are not played have the
  ## number of the World Cup, which is one too.

func finalStageOf*(game: Game; id: CompetitionId): Option[CompetitionId] =
  ## What national teams qualify for in a competition.
  if id == game.famous[europeanQualifiers]: some(game.famous[europeanChampionship])
  elif id == game.famous[worldCupQualifiers]: some(game.famous[worldCup])
  else: none(CompetitionId)

func isFinal*(game: Game; id: CompetitionId; round: CompetitionRound): bool =
  ## Does the match decide who wins the competition?
  round.isLastRound or game.isOneOf(id, superCups)

func isFinal*(game: Game; id: CompetitionId; round: int): bool =
  game.isFinal(id, game.round(id, round))

func isGreatFinal*(game: Game; id: CompetitionId; round: CompetitionRound): bool =
  game.isFinal(id, round) and game.isMajor(id)

func isPlayoff*(game: Game; id: CompetitionId): bool =
  ## Does it follow from what was played before, so that nothing is drawn?
  game.isOneOf(id, playoffs) or game.isOneOf(id, {worldCupPlayoffs})

func isPlayoff*(game: Game; id: CompetitionId; round: int): bool =
  ## Is a round of it like that?
  game.isPlayoff(id) or game.round(id, round).stage == thirdPlacePlayoff

func isInTable*(game: Game; id: CompetitionId; round: int): bool =
  ## Do the matches of the round count for a table?
  game.round(id, round).isInGroups and game.competitions[id].groups != 0

func isGreatEvening*(game: Game; id: CompetitionId; round: int): bool =
  ## Is it a final, or a semi-final that everybody talks about?
  not game.isPlayoff(id, round) and (game.isFinal(id, round) or
    game.round(id, round).isSemiFinal and game.isOneOf(id, greatCups))

func findTier*(game: Game; id: ClubId): int =
  ## How many divisions are above a club's; 3 for those below all that are played.
  if game.isBelowDivisions(id): return belowAll
  var division = game.clubs[id].division
  result = 0
  while division.isSome:
    division = game.competitions[division.get].divisionAbove
    if division.isSome: inc result
