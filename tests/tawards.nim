## The awards of seasons and months, and who gets them, against the original's.

import std/[options, os, sequtils]
import host/[awards_bridge, computer, live_game]
import original_saves/[addresses, league_table_reader, original_memory]
import sim/[awards, honors, squads]
import sim/games except Player

import pairs, player, states, suites

const
  entriesAt = 0x8D'u32 ## in the record of a player, a byte for each competition
  divisionsAt = 0xA44904'u32.listed
  divisionCount = 0x40
  thisSeasonAt = 0xA3B62C'u32.listed
  pastSeasonsAt = 0xA3BCD4'u32.listed
  awardsSize = 0x685'u32
  firstSeasonAt = 0xA44976'u32.listed
  seasonAt = 0xA44975'u32.listed
  todaysMonthAt = 0xA4496E'u32.listed
  monthlyAt = 0x10E070'u32.listed
  nameCount = 20000
  views = 8
  nextCountry = 8
  firstManager = 10 ## of those that can be clicked

proc letPlay(memory: OriginalMemory; countries: seq[Country]) =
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

proc fillSeasons(memory: OriginalMemory) =
  ## Most of the last seasons have awards, but the last two are from before the first season.
  let year = int(memory.read(seasonAt, uint8))
  memory.write(firstSeasonAt, uint8(year - 12))
  memory.fillAwards(thisSeasonAt, year)
  for n in 1 .. 14:
    if n != 4: memory.fillAwards(pastSeasonsAt + uint32(n - 1) * awardsSize, year - n)

proc fillMonths(memory: OriginalMemory) =
  ## Let every month have winners, but not in Germany nor in some divisions.
  let game = memory.readGame
  for month in 1 .. 12:
    for i in 0 ..< 48:
      let place = monthlyAt + uint32((month - 1) * 0xC0 + 4 * i)
      let isMissing = i div 4 > 8 or awardOrder[i div 4] == germany or
        not game.leagues[awardOrder[i div 4]].isPlayed or (month * 5 + i) mod 11 == 0
      memory.write(place, if isMissing: -1'i16 else: int16((month * 37 + i * 11) mod 90))
      memory.write(place + 2, int16((month * 53 + i * 17) mod memory.countClubs))

proc lookAtSeasons(shown: Pair; where: string; countries: int) =
  ## See each view of the awards for each country.
  var pair = shown
  pair.ignoresAnswers = true
  pair.begin(annualAwardsAt, noRegisters, where)
  for country in 1 .. countries:
    for view in 0 ..< views: pair.press(view, where & ", view " & $view & " of " & $country)
    if countries > 1: pair.press(nextCountry, where & ", next country")
  require pair.press(doneControl, where & ", done").isSome
  pair.compareEverything(awardScratch)

proc lookAtMonths(shown: Pair; where: string; countries: int) =
  var pair = shown
  pair.ignoresAnswers = true
  pair.begin(monthlyAwardsAt, noRegisters, where)
  for country in 1 .. countries:
    let managers = pair.original.controlNumbers.filterIt(it in firstManager ..< doneControl)
    if managers.len > 0:
      pair.press(managers[country mod managers.len], where & ", a manager")
      pair.press(doneControl, where & ", back from the manager")
    if countries > 1: pair.press(nextCountry, where & ", next country")
  require pair.press(doneControl, where & ", done").isSome
  pair.compareEverything

const leagueChoices = [@[england], @[scotland, england], @[italy, spain],
                       @[germany, france, netherlands], @[belgium, portugal, scotland]]

const inOrder = [portugal, belgium, netherlands, spain, france, germany, england, italy, scotland]
  ## The first of them that has winners is shown when no person leads a club there.

suite "the page of awards":
  test "is the original's before anybody has won":
    newPair(severalManagers).lookAtSeasons("a new game", 1)

  for choice, leagues in leagueChoices:
    test "is the original's with winners in every season, " & $choice:
      newPair(severalManagers, proc (memory: OriginalMemory) =
        memory.letPlay(leagueChoices[choice])
        memory.fillSeasons).lookAtSeasons("leagues " & $choice, leagueChoices[choice].len)

  test "begins with the country that the original does when nobody plays":
    for i in 1 .. inOrder.high:
      let leagues = @[inOrder[i], inOrder[i - 1]]
      newPair(unattended, proc (memory: OriginalMemory) =
        memory.letPlay(leagues)
        memory.fillSeasons).lookAtSeasons($leagues, leagues.len)

  test "is the original's after a real season":
    if not fileExists(seasonFolder / "1998-08"): skip()
    else: newPair(seasonFolder / "1998-08").lookAtSeasons("1998-08", 1)

suite "the managers of the month":
  for choice, leagues in leagueChoices:
    test "are the original's, " & $choice:
      newPair(severalManagers, proc (memory: OriginalMemory) =
        memory.letPlay(leagueChoices[choice])
        memory.write(todaysMonthAt, uint8(choice + 6))
        memory.fillMonths).lookAtMonths("leagues " & $choice, leagueChoices[choice].len)

  test "are the original's in a real season":
    if not fileExists(seasonFolder / "1998-02"): skip()
    else: newPair(seasonFolder / "1998-02").lookAtMonths("1998-02", 1)

proc playSeason(memory: OriginalMemory; seed: int) =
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

proc give(shown: Pair; routine: Address; where: string): int =
  ## Let the awards be given, and return how many messages came.
  var pair = shown
  pair.ignoresAnswers = true
  var answer = pair.begin(routine, noRegisters, where)
  result = 0
  while answer.isNone:
    inc result
    answer = pair.press(doneControl, where & ", message " & $result)
  pair.compareEverything(pointerScratch & awardScratch)

suite "the giving of awards":
  test "honors the original's players and managers of the year":
    var messages = 0
    for choice, leagues in leagueChoices:
      let pair = newPair(severalManagers, proc (memory: OriginalMemory) =
        memory.letPlay(leagueChoices[choice])
        memory.playSeason(choice))
      messages += pair.give(giveAnnualAwardsAt, "leagues " & $choice)
    check messages > 3

  for month in ["1997-10", "1998-06"]:
    test "honors the best of a real season, " & month:
      if not fileExists(seasonFolder / month): skip()
      else: discard newPair(seasonFolder / month).give(giveAnnualAwardsAt, month)

  test "honors the original's managers of the month":
    var messages = 0
    for choice, leagues in leagueChoices:
      let pair = newPair(severalManagers, proc (memory: OriginalMemory) =
        memory.letPlay(leagueChoices[choice])
        memory.write(todaysMonthAt, uint8([8, 12, 9, 8, 1][choice]))
        memory.playSeason(choice))
      messages += pair.give(giveMonthlyAwardsAt, "leagues " & $choice)
    check messages > 2

  test "honors a fair club, and a player who was good more than once":
    const month = "1997-10"
    if not fileExists(seasonFolder / month): skip()
    else:
      let game = restoreFrom(seasonFolder / month).computer.memory.readGame
      proc countPoints(club: ClubId): int =
        result = 0
        for player in game.clubs[club].squadPlayers:
          result += game.players[player].domesticSeason.discipline
      let fairest = game.findFairest(england, rewardsFouls = false).get
      let dirtiest = game.findFairest(england, rewardsFouls = true).get
      for id, club in game.clubs:
        if club.division.isSome and club.division.get in game.leagues[england].divisions:
          check fairest.countPoints <= id.countPoints
          check dirtiest.countPoints >= id.countPoints
      let best = game.players[game.findBestEuropean.get]
      let lucky = game.players[game.findBestEuropean(countsRareMatches = true).get]
      check lucky.europeanSeason.games == 1
      check best.europeanSeason.games > 3
