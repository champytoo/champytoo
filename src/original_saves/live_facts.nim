## What there is only once in the game in progress, such as the date and the places of famous clubs.

import std/options
import ../io/[layouts, records]
import ../sim/[games, transfers]
import guest_memory, layout, live_competitions

type
  CountryPlaces = object
    ## Where the numbers are that belong to a country.
    isPlayed: Address
    nations, divisions: seq[Address]
    lowerDivision: Address

const
  waysOutAt = [0xA3AF48'u32, 0xA3AF5C]
  (retiredAt, nonLeagueAt, freeTransferAt, schoolboyAt) =
    (0xA3AF38'u32, 0xA3AF42'u32, 0xA3AF48'u32, 0xA3AF5C'u32)
  standInsAt = [0xA3AF38'u32, 0xA3AF40, 0xA3AF42, 0xA3AF48, 0xA3AF5C]
  minorTeamAt = 0xA3AF40'u32
  greatRivalsAt = [@[0xA3AF4A'u32, 0xA3AF5E, 0xA3AF3C], @[0xA3AF56'u32, 0xA3AF4C],
                   @[0xA3AF3E'u32, 0xA3AF46]]
  priceLevelAt = 0x8BC5C8'u32
  dearestTransferAt = 0xA433A8'u32.listed
  feeRecordSize = 0x19
  withoutLateRoundsAt = [0xA44947'u32, 0xA4494B]
  unattachedAt = [0xA3AF40'u32, 0xA3AF42]
  usualRatingAt = 0xA3AF78'u32
  offeredClubAt = 0xA3AF76'u32
  daysPlayedAt = 0xA3AF7A'u32
  weekdayAt = 0xA44970'u32 ## 1 is Sunday
  todayAt = [0xA4496C'u32, 0xA4496E, 0xA4496F] ## day, month and year
  lastTurnAt = [0xA4496B'u32, 0xA44969, 0xA4496D]
  lastSaveAt = [0xA44974'u32, 0xA44968, 0xA44967]
  seasonAt = 0xA44975'u32
  firstSeasonAt = 0xA44976'u32
  seasonsBegunAt = 0xA44978'u32
  closeSeasonAt = 0xA44971'u32
  settingUpAt = 0xA44965'u32
  foreignerRuleAt = 0xA4496A'u32
  slotAt = 0xA44977'u32
  firstYear = 1900
  friendliesAt = [0xA44944'u32, 0xA4494D]
  homeFriendliesAt: array[Country, Address] = [0xA44934'u32, 0xA44933, 0xA44936, 0xA4491B,
    0xA4491F, 0xA44924, 0xA4491D, 0xA44906, 0xA44904]
  specialNationsAt: array[SpecialNation, Address] = [0xA3AF70'u32, 0xA3AF74, 0xA3AF58, 0xA3AF44,
    0xA3AF52, 0xA3AF54, 0xA3AF5A]
  countries: array[Country, CountryPlaces] = [
    CountryPlaces(isPlayed: 0xA448FB, nations: @[0xA3AF70'u32, 0xA3AF64, 0xA3AF6E, 0xA3AF66],
                  divisions: @[0xA44943'u32, 0xA4492B, 0xA4492C, 0xA4492D],
                  lowerDivision: 0xA4493A),
    CountryPlaces(isPlayed: 0xA448FC, nations: @[0xA3AF74'u32],
                  divisions: @[0xA4493C'u32, 0xA4493E, 0xA44942, 0xA44940],
                  lowerDivision: 0xA44938),
    CountryPlaces(isPlayed: 0xA448FE, nations: @[0xA3AF6C'u32],
                  divisions: @[0xA44931'u32, 0xA44932],
                  lowerDivision: 0xA4493D),
    CountryPlaces(isPlayed: 0xA448FF, nations: @[0xA3AF68'u32],
                  divisions: @[0xA4492E'u32, 0xA4492F],
                  lowerDivision: 0xA44928),
    CountryPlaces(isPlayed: 0xA448FD, nations: @[0xA3AF4E'u32],
                  divisions: @[0xA44917'u32, 0xA44918],
                  lowerDivision: 0xA44919),
    CountryPlaces(isPlayed: 0xA44900, nations: @[0xA3AF72'u32],
                  divisions: @[0xA44920'u32, 0xA44922],
                  lowerDivision: 0xA44927),
    CountryPlaces(isPlayed: 0xA44901, nations: @[0xA3AF62'u32],
                  divisions: @[0xA44913'u32, 0xA44914],
                  lowerDivision: 0xA44929),
    CountryPlaces(isPlayed: 0xA44902, nations: @[0xA3AF60'u32],
                  divisions: @[0xA4490E'u32, 0xA4490F],
                  lowerDivision: 0xA44908),
    CountryPlaces(isPlayed: 0xA44903, nations: @[0xA3AF58'u32],
                  divisions: @[0xA4490A'u32, 0xA4490C],
                  lowerDivision: 0xA44907)]

proc writePlayedLeagues*(memory: GuestMemory; leagues: set[Country]) =
  for country, places in countries: memory.write(places.isPlayed.listed, uint8(country in leagues))

func readPlayedLeagues*(memory: GuestMemory): set[Country] =
  result = {}
  for country, places in countries:
    if memory.read(places.isPlayed.listed, uint8) != 0: result.incl country

func readByte(memory: GuestMemory; listing: Address): int =
  int(memory.read(listing.listed, uint8))

func readSlot*(memory: GuestMemory): int = memory.readByte(slotAt)
  ## The number of the place where the game is saved.

func readClubId(memory: GuestMemory; listing: Address): Option[ClubId] =
  let number = memory.read(listing.listed, int16)
  if number < 0: none(ClubId) else: some(ClubId(number))

func readClubIds(memory: GuestMemory; places: openArray[Address]): seq[ClubId] =
  ## The clubs whose numbers are at these places.
  result = @[]
  for place in places:
    let club = memory.readClubId(place)
    if club.isSome: result.add club.get

func readDate(memory: GuestMemory; places: array[3, Address]): Option[Date] =
  let day = memory.readByte(places[0])
  if day == 0: return none(Date)
  some(Date(day: day, month: memory.readByte(places[1]),
            year: firstYear + memory.readByte(places[2])))

func readLastSave*(memory: GuestMemory): Option[Date] = memory.readDate(lastSaveAt)
  ## When the game was saved last, or begun.

func readLeagues(memory: GuestMemory): array[Country, League] =
  result = default(array[Country, League])
  for country, league in result.mpairs:
    league.isPlayed = memory.readByte(countries[country].isPlayed) != 0
    league.nations = memory.readClubIds(countries[country].nations)
    for place in countries[country].divisions:
      league.divisions.add CompetitionId(memory.readByte(place))
    league.lowerDivision = CompetitionId(memory.readByte(countries[country].lowerDivision))
    league.friendlies = CompetitionId(memory.readByte(homeFriendliesAt[country]))

func readFriendlies(memory: GuestMemory; leagues: array[Country, League]): seq[CompetitionId] =
  result = @[]
  for place in friendliesAt: result.add CompetitionId(memory.readByte(place))
  for league in leagues:
    if league.isPlayed: result.add league.friendlies

func openDearestTransfer(memory: GuestMemory; isWriting: bool): Record =
  openRecord(memory.place(dearestTransferAt, feeRecordSize), feeRecordSize, isWriting)

proc writeDearestTransfer*(memory: GuestMemory; dearest: FeeRecord) =
  ## Store the record of the world.
  var fields = dearest
  memory.openDearestTransfer(isWriting = true).exchange(fields)

func readToday*(memory: GuestMemory): Option[Date] = memory.readDate(todayAt)

func readDay*(memory: GuestMemory; game: var Game) =
  ## What changes from day to day.
  game.usualRating = memory.read(usualRatingAt.listed, int16)
  game.offeredClub = memory.readClubId(offeredClubAt)
  game.daysPlayed = int(memory.read(daysPlayedAt.listed, int16))
  game.today = memory.readToday
  game.weekday = Weekday(max(0, memory.readByte(weekdayAt) - 1))
  game.lastTurn = memory.readDate(lastTurnAt)
  game.season = firstYear + memory.readByte(seasonAt)
  game.firstSeason = firstYear + memory.readByte(firstSeasonAt)
  game.seasonsBegun = memory.readByte(seasonsBegunAt)
  game.isCloseSeason = memory.readByte(closeSeasonAt) != 0
  game.isBeingSetUp = memory.readByte(settingUpAt) != 0
  game.hasForeignerRule = memory.readByte(foreignerRuleAt) != 0

proc countSeason*(memory: GuestMemory) =
  ## Another season is over.
  memory.write(seasonsBegunAt.listed, uint8(memory.readByte(seasonsBegunAt) + 1))

func readFacts*(memory: GuestMemory; game: var Game) =
  ## All that is not in one of the lists.
  game.standIns = memory.readClubIds(standInsAt)
  game.unattached = memory.readClubIds(unattachedAt)
  game.waysOut = memory.readClubIds(waysOutAt)
  game.minorTeam = memory.readClubId(minorTeamAt)
  for i, places in greatRivalsAt: game.greatRivals[i] = memory.readClubIds(places)
  game.priceLevel = memory.read(priceLevelAt.listed, float64)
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
