## In which order competitions do every day what is due: arrange matches, draw, and judge what the
## matches of the day before have decided.

import std/options
import ../games

type CompetitionDay* = object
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
