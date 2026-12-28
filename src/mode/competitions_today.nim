## What all competitions do on a day, before its matches: arrange, draw, and judge what the matches
## of the day before have decided.

import std/options
import ../sim/[british_cups, competition_days, continental_cups, european_cups, group_stages,
    league_plans, playoffs, season_days, super_cups, tournaments]
import ../ui/display
import competition_office, cups, european_cups as european_cups_mode, league_days, league_season,
    national_matches, national_playoffs, playoffs as playoffs_mode, qualifiers,
    super_cups as super_cups_mode, tournaments as tournaments_mode

proc playLeague(office: CompetitionOffice; display: Display; division: FamousCompetition) =
  let plan = division.planFor(office.game.season)
  if office.game.today.get.isOn(seasonStart): office.beginLeague(display, plan)
  else: office.settleLeague(display, plan)

proc openSeason(office: CompetitionOffice; display: Display; cup: FamousCompetition) =
  ## Super cups are on the first day.
  if office.game.today.get.isOn(seasonStart):
    office.holdSuperCup(display, cup.superCupFor(office.game.season))

proc playAcrossBorders(office: CompetitionOffice; display: Display;
                       competition: range[worldCup .. worldClubCup]) =
  ## What one competition with teams of several countries does.
  case competition
  of worldCupQualifiers: office.playQualifiers(display, worldCupQualifierPlan)
  of europeanQualifiers: office.playQualifiers(display, europeanQualifierPlan)
  of worldCupPlayoffs: office.holdNationalPlayoffs(display, worldCupPlayoffPlan)
  of worldCup: office.playTournament(display, worldCupPlan)
  of europeanChampionship: office.playTournament(display, europeanChampionshipPlan)
  of internationalFriendlies: office.arrangeNationalFriendlies(display)
  of foreignFriendlies, under21Matches: discard # others arrange these
  of championsLeague: office.playEuropeanCup(display, championsLeaguePlan)
  of cupWinnersCup: office.playEuropeanCup(display, cupWinnersCupPlan)
  of uefaCup: office.playEuropeanCup(display, uefaCupPlan)
  of worldClubCup: office.holdWorldClubCup(display)
  of europeanSuperCup: office.holdEuropeanSuperCup(display)

proc playToday*(office: CompetitionOffice; display: Display; competition: FamousCompetition) =
  ## What one competition does.
  case competition
  of worldCup .. worldClubCup: office.playAcrossBorders(display, competition)
  of englishPremier .. englishThird, scottishPremier .. scottishThird, germanFirst, germanSecond,
      frenchFirst, frenchSecond, italianFirst, italianSecond, spanishFirst, spanishSecond,
      dutchFirst, dutchSecond, belgianFirst, belgianSecond, portugueseFirst, portugueseSecond:
    office.playLeague(display, competition)
  of englishLeagueCup: office.playLeagueCup(display)
  of faCup: office.playCup(display, faCupPlan)
  of windscreenShield: office.playCup(display, windscreenShieldPlan)
  of scottishCup: office.playCup(display, scottishCupPlan)
  of scottishLeagueCup: office.playCup(display, scottishLeagueCupPlan)
  of scottishChallengeCup: office.playCup(display, scottishChallengeCupPlan)
  of germanCup: office.playCup(display, germanCupPlan)
  of germanLeagueCup: office.playCup(display, germanLeagueCupPlan)
  of frenchCup: office.playCup(display, frenchCupPlan)
  of frenchLeagueCup: office.playCup(display, frenchLeagueCupPlan)
  of italianCup: office.playCup(display, italianCupPlan)
  of spanishCup: office.playCup(display, spanishCupPlan)
  of dutchCup: office.playCup(display, dutchCupPlan)
  of belgianCup: office.playCup(display, belgianCupPlan)
  of portugueseCup: office.playCup(display, portugueseCupPlan)
  of charityShield, italianSuperCup, spanishSuperCup, dutchSuperCup, belgianSuperCup,
      portugueseOther:
    office.openSeason(display, competition)
  of englishPlayoffs: office.holdPlayoffs(display, englishPlayoffPlan)
  of scottishPlayoffs: office.holdPlayoffs(display, scottishPlayoffPlan)
  of italianChampionshipPlayoff: office.holdDecider(display, deciderPlans[0])
  of italianRelegationPlayoff: office.holdDecider(display, deciderPlans[1])
  of portugueseChampionshipPlayoff: office.holdDecider(display, deciderPlans[2])
  of dutchPlayoffs: office.holdGroupPlayoffs(display, dutchPlayoffPlan)
  of belgianPlayoffs: office.holdGroupPlayoffs(display, belgianPlayoffPlan)

proc playToday*(office: CompetitionOffice; display: Display) =
  ## What all of them do, in the order of the original. Those of a country without leagues rest.
  for day in dailyOrder:
    if day.country.isNone or office.game.leagues[day.country.get].isPlayed:
      office.begin
      office.playToday(display, day.competition)
