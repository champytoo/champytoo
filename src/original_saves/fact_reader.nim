## What there is only once in the original's memory, such as the date and the famous competitions.

import std/options
import ../io/[layouts, records]
import ../sim/[games, lists]
import ../sim/competitions/famous_competitions
import ../sim/transfers/transfers
import original_memory

# --- Famous competitions ---
# Where the original keeps the numbers of those that it knows by name.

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

func readFamous(memory: OriginalMemory): array[FamousCompetition, CompetitionId] =
  ## The number of each famous competition.
  result = default(array[FamousCompetition, CompetitionId])
  for competition, place in places:
    result[competition] = CompetitionId(memory.read(place.listed, uint8))

# --- Other facts ---

type
  CountryPlaces = object
    ## Where the numbers are that belong to a country.
    isPlayed*: Address
    nations, divisions: seq[Address]
    lowerDivision, friendlies: tuple[code: string; place: Address]
      ## They have no names in `FamousCompetition`, so their English codes are here.

const
  (retiredAt, minorTeamAt, nonLeagueAt, freeTransferAt, schoolboyAt) =
    (0xA3AF38'u32, 0xA3AF40'u32, 0xA3AF42'u32, 0xA3AF48'u32, 0xA3AF5C'u32)
  standInsAt = [retiredAt, minorTeamAt, nonLeagueAt, freeTransferAt, schoolboyAt]
  unattachedAt = [minorTeamAt, nonLeagueAt]
  waysOutAt = [freeTransferAt, schoolboyAt]
  greatRivalsAt = [@[0xA3AF4A'u32, 0xA3AF5E, 0xA3AF3C], @[0xA3AF56'u32, 0xA3AF4C],
                   @[0xA3AF3E'u32, 0xA3AF46]]
  dearestTransferAt = 0xA433A8'u32.listed
  feeRecordSize = 0x19
  withoutLateRoundsAt = [places[europeanSuperCup], places[worldClubCup]]
  usualRatingAt = 0xA3AF78'u32
  offeredClubAt = 0xA3AF76'u32
  daysPlayedAt = 0xA3AF7A'u32
  weekdayAt = 0xA44970'u32 ## 1 is Sunday
  todayAt = [0xA4496C'u32, 0xA4496E, 0xA4496F] ## day, month and year
  lastTurnAt = [0xA4496B'u32, 0xA44969, 0xA4496D]
  lastSaveAt = [0xA44974'u32, 0xA44968, 0xA44967]
  seasonAt = 0xA44975'u32
  firstSeasonAt = 0xA44976'u32
  seasonsBegunAt* = 0xA44978'u32
  closeSeasonAt = 0xA44971'u32
  settingUpAt = 0xA44965'u32
  foreignerRuleAt = 0xA4496A'u32
  friendliesAt = [places[internationalFriendlies], places[foreignFriendlies]]
  specialNationsAt: array[SpecialNation, Address] = [0xA3AF70'u32, 0xA3AF74, 0xA3AF58, 0xA3AF44,
    0xA3AF52, 0xA3AF54, 0xA3AF5A]
  countries*: array[Country, CountryPlaces] = [
    CountryPlaces(isPlayed: 0xA448FB, nations: @[0xA3AF70'u32, 0xA3AF64, 0xA3AF6E, 0xA3AF66],
                  divisions: @[places[englishPremier], places[englishFirst],
                              places[englishSecond], places[englishThird]],
                  lowerDivision: ("ENL", 0xA4493A'u32), friendlies: ("EFR", 0xA44934'u32)),
    CountryPlaces(isPlayed: 0xA448FC, nations: @[0xA3AF74'u32],
                  divisions: @[places[scottishPremier], places[scottishFirst],
                              places[scottishSecond], places[scottishThird]],
                  lowerDivision: ("SNL", 0xA44938'u32), friendlies: ("SFR", 0xA44933'u32)),
    CountryPlaces(isPlayed: 0xA448FE, nations: @[0xA3AF6C'u32],
                  divisions: @[places[germanFirst], places[germanSecond]],
                  lowerDivision: ("GNL", 0xA4493D'u32), friendlies: ("GFR", 0xA44936'u32)),
    CountryPlaces(isPlayed: 0xA448FF, nations: @[0xA3AF68'u32],
                  divisions: @[places[frenchFirst], places[frenchSecond]],
                  lowerDivision: ("FNL", 0xA44928'u32), friendlies: ("FFR", 0xA4491B'u32)),
    CountryPlaces(isPlayed: 0xA448FD, nations: @[0xA3AF4E'u32],
                  divisions: @[places[italianFirst], places[italianSecond]],
                  lowerDivision: ("ISC", 0xA44919'u32), friendlies: ("IFR", 0xA4491F'u32)),
    CountryPlaces(isPlayed: 0xA44900, nations: @[0xA3AF72'u32],
                  divisions: @[places[spanishFirst], places[spanishSecond]],
                  lowerDivision: ("SPN", 0xA44927'u32), friendlies: ("SPF", 0xA44924'u32)),
    CountryPlaces(isPlayed: 0xA44901, nations: @[0xA3AF62'u32],
                  divisions: @[places[dutchFirst], places[dutchSecond]],
                  lowerDivision: ("HNL", 0xA44929'u32), friendlies: ("HFR", 0xA4491D'u32)),
    CountryPlaces(isPlayed: 0xA44902, nations: @[0xA3AF60'u32],
                  divisions: @[places[belgianFirst], places[belgianSecond]],
                  lowerDivision: ("BNL", 0xA44908'u32), friendlies: ("BFR", 0xA44906'u32)),
    CountryPlaces(isPlayed: 0xA44903, nations: @[0xA3AF58'u32],
                  divisions: @[places[portugueseFirst], places[portugueseSecond]],
                  lowerDivision: ("PNL", 0xA44907'u32), friendlies: ("PFR", 0xA44904'u32))]

proc findFamous*(memory: OriginalMemory; codes: openArray[string]) =
  ## Note the numbers after a saved game is restored, by the English codes of all competitions.
  func placeOf(code: string): Option[Address] =
    for competition, known in competitionMarks:
      if known == code: return some(places[competition])
    for country in countries:
      for (known, place) in [country.lowerDivision, country.friendlies]:
        if known == code: return some(place)
    none(Address)
  for number, code in codes:
    let place = code.placeOf
    if place.isSome: memory.write(place.get.listed, uint8(number))

func readByte*(memory: OriginalMemory; listing: Address): int =
  int(memory.read(listing.listed, uint8))

func readClubId(memory: OriginalMemory; listing: Address): Option[ClubId] =
  let number = memory.read(listing.listed, int16)
  if number < 0: none(ClubId) else: some(ClubId(number))

func readClubIds(memory: OriginalMemory; places: openArray[Address]): seq[ClubId] =
  ## The clubs whose numbers are at these places.
  result = @[]
  for place in places:
    let club = memory.readClubId(place)
    if club.isSome: result.add club.get

func readDate(memory: OriginalMemory; places: array[3, Address]): Option[Date] =
  let day = memory.readByte(places[0])
  if day == 0: return none(Date)
  some(Date(day: day, month: memory.readByte(places[1]),
            year: firstYear + memory.readByte(places[2])))

func readLastSave*(memory: OriginalMemory): Option[Date] = memory.readDate(lastSaveAt)
  ## When the game was saved last, or begun.

func readLeagues(memory: OriginalMemory): array[Country, League] =
  result = default(array[Country, League])
  for country, league in result.mpairs:
    league.isPlayed = memory.readByte(countries[country].isPlayed) != 0
    league.nations = memory.readClubIds(countries[country].nations)
    for place in countries[country].divisions:
      league.divisions.add CompetitionId(memory.readByte(place))
    league.lowerDivision = CompetitionId(memory.readByte(countries[country].lowerDivision.place))
    league.friendlies = CompetitionId(memory.readByte(countries[country].friendlies.place))

func readFriendlies(memory: OriginalMemory; leagues: array[Country, League]): seq[CompetitionId] =
  result = @[]
  for place in friendliesAt: result.add CompetitionId(memory.readByte(place))
  for league in leagues:
    if league.isPlayed: result.add league.friendlies

func openDearestTransfer*(memory: OriginalMemory; isWriting: bool): Record =
  openRecord(memory.place(dearestTransferAt, feeRecordSize), feeRecordSize, isWriting)

func readToday*(memory: OriginalMemory): Option[Date] = memory.readDate(todayAt)

func readDay*(memory: OriginalMemory; game: var Game) =
  ## What changes from day to day.
  game.usualRating = memory.read(usualRatingAt.listed, int16)
  game.offeredClub = memory.readClubId(offeredClubAt)
  game.daysPlayed = int(memory.read(daysPlayedAt.listed, int16))
  game.today = memory.readToday
  game.weekday = max(0, memory.readByte(weekdayAt) - 1).meaning(Weekday)
  game.lastTurn = memory.readDate(lastTurnAt)
  game.season = firstYear + memory.readByte(seasonAt)
  game.firstSeason = firstYear + memory.readByte(firstSeasonAt)
  game.seasonsBegun = memory.readByte(seasonsBegunAt)
  game.isCloseSeason = memory.readByte(closeSeasonAt) != 0
  game.isBeingSetUp = memory.readByte(settingUpAt) != 0
  game.hasForeignerRule = memory.readByte(foreignerRuleAt) != 0

func readFacts*(memory: OriginalMemory; game: var Game) =
  ## All that is not in one of the lists.
  game.standIns = memory.readClubIds(standInsAt)
  game.unattached = memory.readClubIds(unattachedAt)
  game.waysOut = memory.readClubIds(waysOutAt)
  game.minorTeam = memory.readClubId(minorTeamAt)
  for i, places in greatRivalsAt: game.greatRivals[i] = memory.readClubIds(places)
  game.withoutLateRounds.setLen(0)
  for place in withoutLateRoundsAt:
    game.withoutLateRounds.add CompetitionId(memory.readByte(place))
  memory.openDearestTransfer(isWriting = false).exchange(game.dearestTransfer)
  game.nonLeague = memory.readClubId(nonLeagueAt)
  game.freeTransfer = memory.readClubId(freeTransferAt)
  game.schoolboy = memory.readClubId(schoolboyAt)
  game.retired = memory.readClubId(retiredAt)
  game.leagues = memory.readLeagues
  for nation, place in specialNationsAt: game.specialNations[nation] = memory.readClubId(place)
  game.friendlies = memory.readFriendlies(game.leagues)
  game.famous = memory.readFamous
  memory.readDay(game)
