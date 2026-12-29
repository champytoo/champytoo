## What all competitions do on a day, before its matches: arrange, draw, and judge what the matches
## of the day before have decided.

import std/options
import ../../sim/calendar
import ../../sim/competitions/[competition_ranks, domestic_cups, european_cups, group_stages,
                               league_plans]
import ../../sim/countries/tournaments
import ../countries/[national_matches, qualifiers]
import cups, league_days, league_season, organizer
import ../countries/tournaments as tournament_days
import european_cups as european_cup_days
import playoffs as playoff_days

proc playLeague(organizer: Organizer; division: FamousCompetition) =
  let plan = division.planFor(organizer.game.season, organizer.kept)
  if organizer.game.today.get.isOn(seasonStart): organizer.beginLeague(plan)
  else: organizer.settleLeague(plan)

proc openSeason(organizer: Organizer; cup: FamousCompetition) =
  ## Super cups are on the first day.
  if organizer.game.today.get.isOn(seasonStart):
    organizer.holdSuperCup(cup.superCupFor(organizer.game.season))

proc playAcrossBorders(organizer: Organizer; competition: range[worldCup .. worldClubCup]) =
  ## What one competition with teams of several countries does.
  case competition
  of worldCupQualifiers: organizer.playQualifiers(worldCupQualifierPlan)
  of europeanQualifiers: organizer.playQualifiers(europeanQualifierPlan)
  of worldCupPlayoffs: organizer.holdNationalPlayoffs(worldCupPlayoffPlan)
  of worldCup: organizer.playTournament(worldCupPlan)
  of europeanChampionship: organizer.playTournament(europeanChampionshipPlan)
  of internationalFriendlies: organizer.arrangeNationalFriendlies
  of foreignFriendlies, under21Matches: discard # others arrange these
  of championsLeague: organizer.playEuropeanCup(championsLeaguePlan)
  of cupWinnersCup: organizer.playEuropeanCup(cupWinnersCupPlan)
  of uefaCup: organizer.playEuropeanCup(uefaCupPlan)
  of worldClubCup: organizer.holdWorldClubCup
  of europeanSuperCup: organizer.holdEuropeanSuperCup

proc playToday*(organizer: Organizer; competition: FamousCompetition) =
  ## What one competition does.
  case competition
  of worldCup .. worldClubCup: organizer.playAcrossBorders(competition)
  of englishPremier .. englishThird, scottishPremier .. scottishThird, germanFirst, germanSecond,
      frenchFirst, frenchSecond, italianFirst, italianSecond, spanishFirst, spanishSecond,
      dutchFirst, dutchSecond, belgianFirst, belgianSecond, portugueseFirst, portugueseSecond:
    organizer.playLeague(competition)
  of englishLeagueCup: organizer.playLeagueCup
  of faCup: organizer.playCup(faCupPlan)
  of windscreenShield: organizer.playCup(windscreenShieldPlan)
  of scottishCup: organizer.playCup(scottishCupPlan)
  of scottishLeagueCup: organizer.playCup(scottishLeagueCupPlan)
  of scottishChallengeCup: organizer.playCup(scottishChallengeCupPlan)
  of germanCup: organizer.playCup(germanCupPlan)
  of germanLeagueCup: organizer.playCup(germanLeagueCupPlan)
  of frenchCup: organizer.playCup(frenchCupPlan)
  of frenchLeagueCup: organizer.playCup(frenchLeagueCupPlan)
  of italianCup: organizer.playCup(italianCupPlan)
  of spanishCup: organizer.playCup(spanishCupPlan)
  of dutchCup: organizer.playCup(dutchCupPlan)
  of belgianCup: organizer.playCup(belgianCupPlan)
  of portugueseCup: organizer.playCup(portugueseCupPlan)
  of charityShield, italianSuperCup, spanishSuperCup, dutchSuperCup, belgianSuperCup,
      portugueseOther:
    organizer.openSeason(competition)
  of englishPlayoffs: organizer.holdPlayoffs(englishPlayoffPlan)
  of scottishPlayoffs: organizer.holdPlayoffs(scottishPlayoffPlan)
  of italianChampionshipPlayoff: organizer.holdDecider(deciderPlans[0])
  of italianRelegationPlayoff: organizer.holdDecider(deciderPlans[1])
  of portugueseChampionshipPlayoff: organizer.holdDecider(deciderPlans[2])
  of dutchPlayoffs: organizer.holdGroupPlayoffs(dutchPlayoffPlan)
  of belgianPlayoffs: organizer.holdGroupPlayoffs(belgianPlayoffPlan)

proc playToday*(organizer: Organizer) =
  ## What all of them do, in the order of the original. Those of a country without leagues rest.
  for day in dailyOrder:
    if day.country.isNone or organizer.game.leagues[day.country.get].isPlayed:
      organizer.playToday(day.competition)
