## Where the original keeps the numbers of the competitions that it knows by name.

import std/options
import ../sim/lists
import ../sim/competitions/famous_competitions
import addresses, original_memory

const
  places: array[FamousCompetition, Address] = [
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
    portugueseOther: 0xA4490D, portugueseChampionshipPlayoff: 0xA44909]
  otherPlaces = {"EFR": 0xA44934'u32, "ENL": 0xA4493A, "SFR": 0xA44933, "SNL": 0xA44938,
    "GFR": 0xA44936, "GNL": 0xA4493D, "FFR": 0xA4491B, "FNL": 0xA44928, "IFR": 0xA4491F,
    "ISC": 0xA44919, "SPF": 0xA44924, "SPN": 0xA44927, "HFR": 0xA4491D, "HNL": 0xA44929,
    "BFR": 0xA44906, "BNL": 0xA44908, "PFR": 0xA44904, "PNL": 0xA44907}
    ## friendlies and lower divisions

func readFamous*(memory: OriginalMemory): array[FamousCompetition, CompetitionId] =
  ## The number of each famous competition.
  result = default(array[FamousCompetition, CompetitionId])
  for competition, place in places:
    result[competition] = CompetitionId(memory.read(place.listed, uint8))

proc findFamous*(memory: OriginalMemory; codes: openArray[string]) =
  ## Note the numbers after a saved game is restored, by the English codes of all competitions.
  func placeOf(code: string): Option[Address] =
    for competition, known in competitionMarks:
      if known == code: return some(places[competition])
    for (known, place) in otherPlaces:
      if known == code: return some(place)
    none(Address)
  for number, code in codes:
    let place = code.placeOf
    if place.isSome: memory.write(place.get.listed, uint8(number))
