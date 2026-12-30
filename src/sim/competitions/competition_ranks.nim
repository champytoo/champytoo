## Which competitions there are, what sets some of them and of their rounds apart from the others,
## and in which order they have their turn.

import std/options
import ../[games, teams]

const leaguesInOriginal* = 3 ## The original has no room for more in one game.

func countLeagues*(game: Game): int =
  ## Of how many countries the leagues are played.
  result = 0
  for league in game.leagues: result += ord(league.isPlayed)

# --- Competition ranks ---
# What sets some competitions and rounds apart from the others.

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
    netherlands: {dutchPlayoffs}, belgium: {}, portugal: {portugueseChampionshipPlayoff}]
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
  ## Is it one of these? Those of countries whose leagues are not played have the number of the
  ## World Cup, which does not make it one of them.
  if id == game.famous[worldCup]: return worldCup in wanted
  for competition in wanted:
    if game.famous[competition] == id: return true
  false

func isOneOf(game: Game; id: CompetitionId; wanted: CompetitionsOfCountries): bool =
  for competitions in wanted:
    if game.isOneOf(id, competitions): return true
  false

func isDrawn*(game: Game; id: CompetitionId; forgetsDutch = false): bool =
  ## Is it a cup whose draws everybody can look at? The original forgot the one of the Netherlands.
  game.isOneOf(id, drawnCups) and not (forgetsDutch and id == game.famous[dutchCup])

func isMajor*(game: Game; id: CompetitionId): bool = game.isOneOf(id, majorCompetitions)
  ## Is it one that people talk about?

func finalStageOf*(game: Game; id: CompetitionId): Option[CompetitionId] =
  ## What a country qualifies for in a competition, if it is about that.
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

func isPlayoff*(game: Game; id: CompetitionId; takesTitleForCup = false): bool =
  ## Does it follow from what was played before, so that nothing is drawn? The original
  ## `takesTitleForCup` when two clubs of Portugal play for the title.
  if takesTitleForCup and game.isOneOf(id, {portugueseChampionshipPlayoff}): return false
  game.isOneOf(id, playoffs) or game.isOneOf(id, {worldCupPlayoffs})

func isPlayoff*(game: Game; id: CompetitionId; round: int; takesTitleForCup = false): bool =
  ## Is a round of it like that?
  game.isPlayoff(id, takesTitleForCup) or game.round(id, round).stage == thirdPlacePlayoff

func isInTable*(game: Game; id: CompetitionId; round: int): bool =
  ## Do the matches of the round count for a table?
  game.round(id, round).isInGroups and game.competitions[id].groups != 0

func isGreatEvening*(game: Game; id: CompetitionId; round: int; takesTitleForCup: bool): bool =
  ## Is it a final, or a semi-final that everybody talks about?
  not game.isPlayoff(id, round, takesTitleForCup) and (game.isFinal(id, round) or
    game.round(id, round).isSemiFinal and game.isOneOf(id, greatCups))

func weighStage*(game: Game; competition: CompetitionId): int =
  ## How much it counts to come through a stage, in percent. Early rounds of cups count less.
  const levels = [(64, 75), (32, 80), (16, 85), (8, 90), (4, 95)] ## teams left at least
  if not game.isMajor(competition) or
      game.isOneOf(competition, {worldCup, europeanChampionship}): return 100
  for (teams, weight) in levels:
    if game.competitions[competition].teamsLeft >= teams: return weight
  100

func findTier*(game: Game; id: ClubId): int =
  ## How many divisions are above a club's; 3 for those below all that are played.
  if game.isBelowDivisions(id): return belowAll
  var division = game.clubs[id].division
  result = 0
  while division.isSome:
    division = game.competitions[division.get].divisionAbove
    if division.isSome: inc result

# --- Competition days ---
# In which order competitions do every day what is due: arrange matches, draw, and judge what the
# matches of the day before have decided.

type CompetitionDay = object
  competition*: FamousCompetition
  country*: Option[Country] ## that it belongs to; without a league there it rests

func international(competitions: varargs[FamousCompetition]): seq[CompetitionDay] =
  result = @[]
  for competition in competitions: result.add CompetitionDay(competition: competition)

func with(country: Country; competitions: varargs[FamousCompetition]): seq[CompetitionDay] =
  result = @[]
  for competition in competitions:
    result.add CompetitionDay(competition: competition, country: some(country))

const dailyOrder* =
  international(worldCupQualifiers, worldCupPlayoffs, worldCup, europeanQualifiers,
                europeanChampionship, internationalFriendlies) &
  international(championsLeague, cupWinnersCup, uefaCup, worldClubCup, europeanSuperCup) &
  england.with(faCup, englishLeagueCup, windscreenShield, charityShield, englishPremier,
               englishFirst, englishSecond, englishThird, englishPlayoffs) &
  scotland.with(scottishCup, scottishLeagueCup, scottishChallengeCup, scottishPremier,
                scottishFirst, scottishSecond, scottishThird, scottishPlayoffs) &
  germany.with(germanCup, germanLeagueCup, germanFirst, germanSecond) &
  france.with(frenchCup, frenchLeagueCup, frenchFirst, frenchSecond) &
  italy.with(italianCup, italianFirst, italianSecond, italianSuperCup, italianChampionshipPlayoff,
             italianRelegationPlayoff) &
  spain.with(spanishCup, spanishSuperCup, spanishFirst, spanishSecond) &
  netherlands.with(dutchCup, dutchSuperCup, dutchFirst, dutchSecond, dutchPlayoffs) &
  belgium.with(belgianCup, belgianSuperCup, belgianFirst, belgianSecond, belgianPlayoffs) &
  portugal.with(portugueseCup, portugueseOther, portugueseFirst, portugueseSecond,
                portugueseChampionshipPlayoff)
    ## The leagues and cups between countries come first, then those of each country. Its leagues
    ## come behind its cups, which say on what days there is room for them.
