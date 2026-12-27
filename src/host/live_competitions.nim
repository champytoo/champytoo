## Where the original keeps the numbers of the competitions that it knows by name.

import ../sim/[famous_competitions, lists]
import guest_memory, layout

const places: array[FamousCompetition, Address] = [
  worldCup: 0xA44949'u32, worldCupQualifiers: 0xA4494E, worldCupPlayoffs: 0xA4494A,
  europeanChampionship: 0xA44945,
  europeanQualifiers: 0xA44946, internationalFriendlies: 0xA44944,
  foreignFriendlies: 0xA4494D, under21Matches: 0xA44956,
  championsLeague: 0xA4494F, cupWinnersCup: 0xA44951, uefaCup: 0xA4494C,
  europeanSuperCup: 0xA44947, worldClubCup: 0xA4494B,
  englishPremier: 0xA44943, englishFirst: 0xA4492B, englishSecond: 0xA4492C,
  englishThird: 0xA4492D, faCup: 0xA44950, englishLeagueCup: 0xA44955,
  windscreenShield: 0xA44958, charityShield: 0xA44948, englishPlayoffs: 0xA4493F,
  scottishPremier: 0xA4493C, scottishFirst: 0xA4493E, scottishSecond: 0xA44942,
  scottishThird: 0xA44940, scottishCup: 0xA44930, scottishLeagueCup: 0xA44937,
  scottishChallengeCup: 0xA44941, scottishPlayoffs: 0xA4493B,
  germanFirst: 0xA44931, germanSecond: 0xA44932, germanCup: 0xA44935, germanLeagueCup: 0xA44939,
  frenchFirst: 0xA4492E, frenchSecond: 0xA4492F, frenchCup: 0xA44916, frenchLeagueCup: 0xA44921,
  italianFirst: 0xA44917, italianSecond: 0xA44918, italianCup: 0xA4491E,
  italianSuperCup: 0xA4491A, italianChampionshipPlayoff: 0xA44926,
  italianRelegationPlayoff: 0xA44923,
  spanishFirst: 0xA44920, spanishSecond: 0xA44922, spanishCup: 0xA44925,
  spanishSuperCup: 0xA4492A,
  dutchFirst: 0xA44913, dutchSecond: 0xA44914, dutchCup: 0xA4491C, dutchSuperCup: 0xA44915,
  dutchPlayoffs: 0xA44912,
  belgianFirst: 0xA4490E, belgianSecond: 0xA4490F, belgianCup: 0xA44905,
  belgianPlayoffs: 0xA4490B, belgianSuperCup: 0xA44910,
  portugueseFirst: 0xA4490A, portugueseSecond: 0xA4490C, portugueseCup: 0xA44911,
  portugueseOther: 0xA4490D]

func readFamous*(memory: GuestMemory): array[FamousCompetition, CompetitionId] =
  ## The number of each famous competition.
  for competition, place in places:
    result[competition] = CompetitionId(memory.read(place.listed, uint8))
