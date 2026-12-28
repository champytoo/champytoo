## The awards of seasons and months in the original's memory.

import std/options
import ../io/[award_layouts, texts]
import ../sim/games
import ../sim/competitions/awards
import addresses, name_table, original_memory

const
  thisSeasonAt* = 0xA3B62C'u32.listed
  pastSeasonsAt* = 0xA3BCD4'u32.listed
  pastSeasons* = 14
  monthlyAwardsAt* = 0x10E070'u32.listed
  nobody = -1
  firstYear* = 1900

func readName(memory: OriginalMemory; place: Address): string =
  ## Only the lower half of the number means something, as in `match_names.nim`.
  memory.readText(memory.readNameText(int(memory.read(place, uint16)))).decode

func readWinner(memory: OriginalMemory; start: Address; place: WinnerPlace): Winner =
  Winner(firstName: memory.readName(start + uint32(place.firstName)),
         secondName: memory.readName(start + uint32(place.secondName)),
         club: ClubId(memory.read(start + uint32(place.club), int32)))

func readAwards(memory: OriginalMemory; start: Address; country: Country;
                divisions: int): CountryAwards =
  for award, winner in result.players.mpairs:
    winner = memory.readWinner(start, playerPlace(country, award))
  for division in 0 ..< divisions:
    result.divisions.add DivisionAwards(
      manager: memory.readWinner(start, managerPlace(country, division)),
      topScorer: memory.readWinner(start, scorerPlace(country, division)),
      goals: int(memory.read(start + uint32(goalsPlace(country, division)), int8)))
  result.fairPlay = ClubId(memory.read(start + uint32(fairPlayPlace(country)), int16))

func readAnnualAwards*(memory: OriginalMemory; game: Game): seq[AnnualAwards] =
  ## The awards of this season and of those before, the latest first, in the countries whose leagues
  ## are played.
  result = @[]
  for yearsAgo in 0 .. pastSeasons:
    let start = if yearsAgo == 0: thisSeasonAt
                else: pastSeasonsAt + uint32((yearsAgo - 1) * annualAwardsSize)
    let year = int(memory.read(start + uint32(seasonPlace), uint8))
    var awards = AnnualAwards(season: if year == 0: none(int) else: some(firstYear + year))
    awards.european = memory.readWinner(start, europeanPlace)
    for country in game.listPlayed:
      awards.countries[country] =
        memory.readAwards(start, country, game.leagues[country].divisions.len)
    result.add awards

func readMonthlyAwards*(memory: OriginalMemory; game: Game): MonthlyAwards =
  ## The managers of the month, in the countries whose leagues are played.
  result = default(MonthlyAwards)
  for month, countries in result.mpairs:
    for country in game.listPlayed:
      for division in 0 ..< game.leagues[country].divisions.len:
        let place = monthlyAwardsAt + uint32(monthlyPlace(month, country, division))
        let manager = memory.read(place, int16)
        countries[country].add(
          if manager <= nobody: none(MonthlyAward)
          else: some(MonthlyAward(manager: ManagerId(manager),
                                  club: ClubId(memory.read(place + 2, int16)))))
