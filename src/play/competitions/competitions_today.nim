## What all competitions do on a day, before its matches: arrange, draw, and judge what the matches
## of the day before have decided.

import std/options
import ../../sim/season_days
import ../../sim/competitions/[british_cups, competition_days, continental_cups, european_cups,
                               group_stages, league_plans, playoffs, super_cups]
import ../../sim/countries/tournaments
import ../../ui/display
import ../countries/[national_matches, national_playoffs, qualifiers,
                     tournaments as tournament_days]
import cups, european_cups as european_cup_days, league_days, league_season, organizer,
       playoffs as playoff_days, super_cups as super_cup_days

proc playLeague(organizer: Organizer; display: Display; division: FamousCompetition) =
  let plan = division.planFor(organizer.game.season, organizer.kept)
  if organizer.game.today.get.isOn(seasonStart): organizer.beginLeague(display, plan)
  else: organizer.settleLeague(display, plan)

proc openSeason(organizer: Organizer; display: Display; cup: FamousCompetition) =
  ## Super cups are on the first day.
  if organizer.game.today.get.isOn(seasonStart):
    organizer.holdSuperCup(display, cup.superCupFor(organizer.game.season))

proc playAcrossBorders(organizer: Organizer; display: Display;
                       competition: range[worldCup .. worldClubCup]) =
  ## What one competition with teams of several countries does.
  case competition
  of worldCupQualifiers: organizer.playQualifiers(display, worldCupQualifierPlan)
  of europeanQualifiers: organizer.playQualifiers(display, europeanQualifierPlan)
  of worldCupPlayoffs: organizer.holdNationalPlayoffs(display, worldCupPlayoffPlan)
  of worldCup: organizer.playTournament(display, worldCupPlan)
  of europeanChampionship: organizer.playTournament(display, europeanChampionshipPlan)
  of internationalFriendlies: organizer.arrangeNationalFriendlies(display)
  of foreignFriendlies, under21Matches: discard # others arrange these
  of championsLeague: organizer.playEuropeanCup(display, championsLeaguePlan)
  of cupWinnersCup: organizer.playEuropeanCup(display, cupWinnersCupPlan)
  of uefaCup: organizer.playEuropeanCup(display, uefaCupPlan)
  of worldClubCup: organizer.holdWorldClubCup(display)
  of europeanSuperCup: organizer.holdEuropeanSuperCup(display)

proc playToday*(organizer: Organizer; display: Display; competition: FamousCompetition) =
  ## What one competition does.
  case competition
  of worldCup .. worldClubCup: organizer.playAcrossBorders(display, competition)
  of englishPremier .. englishThird, scottishPremier .. scottishThird, germanFirst, germanSecond,
      frenchFirst, frenchSecond, italianFirst, italianSecond, spanishFirst, spanishSecond,
      dutchFirst, dutchSecond, belgianFirst, belgianSecond, portugueseFirst, portugueseSecond:
    organizer.playLeague(display, competition)
  of englishLeagueCup: organizer.playLeagueCup(display)
  of faCup: organizer.playCup(display, faCupPlan)
  of windscreenShield: organizer.playCup(display, windscreenShieldPlan)
  of scottishCup: organizer.playCup(display, scottishCupPlan)
  of scottishLeagueCup: organizer.playCup(display, scottishLeagueCupPlan)
  of scottishChallengeCup: organizer.playCup(display, scottishChallengeCupPlan)
  of germanCup: organizer.playCup(display, germanCupPlan)
  of germanLeagueCup: organizer.playCup(display, germanLeagueCupPlan)
  of frenchCup: organizer.playCup(display, frenchCupPlan)
  of frenchLeagueCup: organizer.playCup(display, frenchLeagueCupPlan)
  of italianCup: organizer.playCup(display, italianCupPlan)
  of spanishCup: organizer.playCup(display, spanishCupPlan)
  of dutchCup: organizer.playCup(display, dutchCupPlan)
  of belgianCup: organizer.playCup(display, belgianCupPlan)
  of portugueseCup: organizer.playCup(display, portugueseCupPlan)
  of charityShield, italianSuperCup, spanishSuperCup, dutchSuperCup, belgianSuperCup,
      portugueseOther:
    organizer.openSeason(display, competition)
  of englishPlayoffs: organizer.holdPlayoffs(display, englishPlayoffPlan)
  of scottishPlayoffs: organizer.holdPlayoffs(display, scottishPlayoffPlan)
  of italianChampionshipPlayoff: organizer.holdDecider(display, deciderPlans[0])
  of italianRelegationPlayoff: organizer.holdDecider(display, deciderPlans[1])
  of portugueseChampionshipPlayoff: organizer.holdDecider(display, deciderPlans[2])
  of dutchPlayoffs: organizer.holdGroupPlayoffs(display, dutchPlayoffPlan)
  of belgianPlayoffs: organizer.holdGroupPlayoffs(display, belgianPlayoffPlan)

proc playToday*(organizer: Organizer; display: Display) =
  ## What all of them do, in the order of the original. Those of a country without leagues rest.
  for day in dailyOrder:
    if day.country.isNone or organizer.game.leagues[day.country.get].isPlayed:
      organizer.playToday(display, day.competition)
