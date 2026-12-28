## Made-up awards and seasons in the original's memory, so that the pages about them and their rules
## meet all kinds of leagues, winners and players.

import std/options
import original_saves/[addresses, league_table_reader, original_memory]
import host/live_game
import sim/competitions/awards
import sim/games except Player

const
  annualAwardsAt* = 0x26558'u32 ## the pages
  monthlyAwardsAt* = 0x291BC'u32
  giveAnnualAwardsAt* = 0x280AC'u32
  giveMonthlyAwardsAt* = 0x29CC0'u32
  entriesAt = 0x8D'u32 ## in the record of a player, a byte for each competition
  divisionsAt = 0xA44904'u32.listed
  divisionCount = 0x40
  thisSeasonAt = 0xA3B62C'u32.listed
  pastSeasonsAt = 0xA3BCD4'u32.listed
  awardsSize = 0x685'u32
  firstSeasonAt = 0xA44976'u32.listed
  seasonAt = 0xA44975'u32.listed
  todaysMonthAt* = 0xA4496E'u32.listed
  monthlyAt = 0x10E070'u32.listed
  nameCount = 20000
  leagueChoices* = [@[england], @[scotland, england], @[italy, spain],
                    @[germany, france, netherlands], @[belgium, portugal, scotland]]
  inOrder* = [portugal, belgium, netherlands, spain, france, germany, england, italy, scotland]
    ## The first of them that has winners is shown when no person leads a club there.

proc letPlay*(memory: OriginalMemory; countries: seq[Country]) =
  ## Let these leagues be played, with English divisions where they have none.
  ## The clubs there are from all of these countries.
  var played: set[Country]
  for country in countries: played.incl country
  memory.writePlayedLeagues(played)
  let game = memory.readGame
  for id, club in game.clubs:
    if club.division.isNone or club.division.get notin game.leagues[england].divisions: continue
    var changed = club
    changed.nation = some(game.leagues[countries[int(id) mod countries.len]].nations[0])
    memory.writeClub(id, changed)
  for i in 0 ..< divisionCount:
    let place = divisionsAt + uint32(i)
    if int(memory.read(place, uint8)) in [0, 255]:
      memory.write(place, uint8(game.leagues[england].divisions[i mod 4]))

proc fillAwards(memory: OriginalMemory; start: Address; year: int) =
  ## Let a season have all kinds of winners.
  let clubs = memory.countClubs
  var turn = 31 * year
  proc next(limit: int): int =
    turn = (turn * 1103 + 12345) mod 1_000_003
    turn mod limit
  proc number(offset, limit: int) = memory.write(start + uint32(offset), int32(next(limit)))
  memory.write(start, uint8(year))
  for (offset, limit) in [(1, nameCount), (5, nameCount), (9, clubs)]: number(offset, limit)
  for i in 0 ..< 108: number(13 + 4 * i, if i mod 36 < 24: nameCount else: clubs)
  for i in 0 ..< 48:
    let place = 0x1BD + 25 * i
    memory.write(start + uint32(place), int8(next(45)))
    for part in 0 ..< 6: number(place + 1 + 4 * part, if part mod 3 == 2: clubs else: nameCount)
  for i in 0 ..< 12: memory.write(start + uint32(0x66D + 2 * i), int16(next(clubs)))

proc fillSeasons*(memory: OriginalMemory) =
  ## Most of the last seasons have awards, but the last two are from before the first season.
  let year = int(memory.read(seasonAt, uint8))
  memory.write(firstSeasonAt, uint8(year - 12))
  memory.fillAwards(thisSeasonAt, year)
  for n in 1 .. 14:
    if n != 4: memory.fillAwards(pastSeasonsAt + uint32(n - 1) * awardsSize, year - n)

proc fillMonths*(memory: OriginalMemory) =
  ## Let every month have winners, but not in Germany nor in some divisions.
  let game = memory.readGame
  for month in 1 .. 12:
    for i in 0 ..< 48:
      let place = monthlyAt + uint32((month - 1) * 0xC0 + 4 * i)
      let isMissing = i div 4 > 8 or awardOrder[i div 4] == germany or
        not game.leagues[awardOrder[i div 4]].isPlayed or (month * 5 + i) mod 11 == 0
      memory.write(place, if isMissing: -1'i16 else: int16((month * 37 + i * 11) mod 90))
      memory.write(place + 2, int16((month * 53 + i * 17) mod memory.countClubs))

proc playSeason*(memory: OriginalMemory; seed: int) =
  ## Let everybody have played a season, some in Europe or for their country, and all managers have
  ## points. Many are from the countries that are played: without a young player from there the
  ## original gives up. Whoever plays for a club in a division has to do with that.
  var turn = seed
  proc next(limit: int): int =
    turn = (turn * 1103 + 12345) mod 1_000_003
    turn mod limit
  proc playMatches(most: int): PlayingRecord =
    let games = next(most + 1)
    PlayingRecord(games: games, goals: next(games + 1), assists: next(games div 2 + 1),
                  ratingSum: games * (5 + next(4)) + next(games + 1), bestMan: next(3),
                  yellowCards: next(9), redCards: next(4), discipline: next(40))
  let game = memory.readGame
  var played: seq[ClubId]
  var divisions: seq[(CompetitionId, seq[ClubId])]
  for league in game.leagues:
    if league.isPlayed:
      played.add league.nations[0]
      for division in league.divisions: divisions.add (division, memory.readEntrants(division))
  for id, player in game.players:
    var changed = player
    changed.domesticSeason = playMatches(38)
    changed.europeanSeason = if next(3) == 0: playMatches(12) else: PlayingRecord()
    changed.nationalSeason = if next(3) == 0: playMatches(12) else: PlayingRecord()
    changed.season = changed.domesticSeason + changed.europeanSeason
    if next(4) == 0:
      changed.nation = some(played[next(played.len)])
      changed.born.year = game.today.get.year - [21, 22, 24, 25, 25][next(5)]
    memory.writePlayer(id, changed)
    for (division, teams) in divisions:
      if player.club.isSome and player.club.get in teams:
        memory.write(id.placeOf.address + entriesAt + uint32(division), uint8(next(9) != 0))
  for id, manager in game.managers:
    var changed = manager
    changed.points = next(400) - 50 + (if manager.human.isSome: 200 * next(2) else: 0)
    changed.monthPoints = next(90) - 20 + (if manager.human.isSome: 60 * next(2) else: 0)
    memory.writeManager(id, changed)
