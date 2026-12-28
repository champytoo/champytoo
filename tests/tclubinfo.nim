## The pages about what clubs and countries have done, against the original's.

import std/[options, os, sequtils, strutils]
import host/[club_info_bridge, computer, live_game, live_records, processor, stand_ins]
import io/[club_record_layouts, records]
import original_saves/[addresses, original_memory]
import sim/[club_history, club_records, season_books]
import ui/record_texts
import sim/games except Player
import pairs, player, states, suites

const
  loadSeasons = 0x3BF80'u32
  firstSeasonAt = 0xA44976'u32.listed
  competitionsAt = 0x172D08'u32.listed
  competitionSize = 0x7D4
  firstChoice = 10
  managerControl = 90
  nameCount = 20000
  arsenal = ClubId(592)
  juventus = ClubId(1159) # of a league that is not played
  nobodysClub = ClubId(3)

type Dice = object
  turn: int

proc roll(dice: var Dice; limit: int): int =
  dice.turn = (dice.turn * 1103 + 12345) mod 1_000_003
  dice.turn mod limit

proc makeOccasion(dice: var Dice; game: Game; year: int): Occasion =
  let competition = CompetitionId(dice.roll(game.competitions.len))
  Occasion(day: 1 + dice.roll(28), month: 1 + dice.roll(12), season: year, competition: competition,
           round: dice.roll(max(game.competitions[competition].rounds.len, 1)),
           opponent: ClubId(dice.roll(game.clubs.len)))

proc makeNames(dice: var Dice): HolderNames =
  HolderNames(first: dice.roll(nameCount), second: dice.roll(nameCount))

proc makeScore(dice: var Dice; game: Game; club: ClubId; year: int): ScoreRecord =
  result = ScoreRecord(occasion: dice.makeOccasion(game, year), goalsFor: dice.roll(12),
                       goalsAgainst: dice.roll(12))
  result.ground = [club, result.occasion.opponent, ClubId(dice.roll(game.clubs.len))][dice.roll(3)]

proc makeFee(dice: var Dice; game: Game; year: int): FeeRecord =
  let names = dice.makeNames
  FeeRecord(date: some(Date(day: 1 + dice.roll(28), month: 1 + dice.roll(12), year: year)),
            firstName: names.first, secondName: names.second,
            otherClub: some(ClubId(dice.roll(game.clubs.len))),
            fee: [0.0, 750.0, 25_000.0, 1_250_000.0, 15_000_000.0][dice.roll(5)],
            tribunals: dice.roll(2), exchanges: dice.roll(2))

proc makeRecords(dice: var Dice; game: Game; club: ClubId; year: int): ClubRecords =
  for crowd in [addr result.crowds.biggest, addr result.crowds.smallest]:
    crowd[] = CrowdRecord(occasion: dice.makeOccasion(game, year), crowd: dice.roll(120_000))
  result.crowds.season = year
  result.crowds.matches = 1 + dice.roll(40)
  result.crowds.sum = dice.roll(2_000_000)
  for feat in result.seasons.mitems:
    feat = SeasonRecord(season: year, number: dice.roll(60), names: dice.makeNames)
  let games = 1 + dice.roll(50)
  result.bestAverage = AverageRecord(season: year, games: games, ratingSum: dice.roll(10 * games),
                                     names: dice.makeNames)
  let score = dice.makeScore(game, club, year)
  result.goalsInMatch = MatchRecord(occasion: score.occasion, ground: score.ground,
                                    goals: score.goalsFor, names: dice.makeNames)

proc makeBook(dice: var Dice; game: Game; club: ClubId; year: int): SeasonBook =
  ## A season in which everything has happened, or in some of the places nothing.
  let divisions = CompetitionId(0) & game.leagues[england].divisions
  result.league = LeagueFinish(season: some(year), division: divisions[dice.roll(5)],
    position: 1 + dice.roll(24), played: dice.roll(47), won: dice.roll(30), drawn: dice.roll(20),
    lost: dice.roll(20), goalsFor: dice.roll(130), goalsAgainst: dice.roll(130),
    points: dice.roll(110))
  for id, competition in game.competitions:
    template cup: untyped = result.cups[int(id)]
    # The original has no room for the buttons of more than 16.
    if int(id) mod 4 != int(club) mod 4 or dice.roll(4) == 0 or competition.kind == league: continue
    case dice.roll(4)
    of 0: cup = CupFinish(season: some(year), ending: winners)
    of 1: cup = CupFinish(season: some(year), ending: runnersUp)
    of 2: cup = CupFinish(season: some(year), ending: noEnding)
    else:
      let rounds = competition.rounds.filterIt(it.stage != noStage)
      if rounds.len > 0:
        cup = CupFinish(season: some(year), ending: lastRound, round: rounds[dice.roll(rounds.len)])
  result.records = dice.makeRecords(game, club, year)
  result.biggestWin = dice.makeScore(game, club, year)
  result.biggestDefeat = dice.makeScore(game, club, year)
  result.dearestPurchase = dice.makeFee(game, year)
  result.dearestSale = dice.makeFee(game, year)

proc write(memory: OriginalMemory; place: Address; book: SeasonBook) =
  var fields = book
  openRecord(memory.place(place, seasonBookSize), seasonBookSize, isWriting = true).exchange(fields)

func entrantsOf(competition: CompetitionId): Address =
  ## Where the first team that takes part is.
  competitionsAt + uint32(int(competition) * competitionSize) + 0x58

proc fillHistory(memory: OriginalMemory; club: ClubId) =
  ## Let a club have played for 13 seasons, and have spent and earned money.
  let game = memory.readGame
  var dice = Dice(turn: 77 * int(club))
  memory.write(firstSeasonAt, uint8(game.season - 1900 - 12))
  let start = club.placeOf.address
  memory.write(start + thisSeasonAt, dice.makeBook(game, club, game.season))
  var best = dice.makeBook(game, club, game.season - 5)
  (best.records.crowds.biggest.occasion.day, best.records.crowds.biggest.occasion.month) = (15, 7)
  (best.records.crowds.smallest.occasion.day, best.records.crowds.smallest.occasion.month) = (16, 7)
  memory.write(start + allSeasonsAt, best) # with crowds on both sides of the end of a season
  for division in game.leagues[england].divisions: # which all together have one button
    memory.write(entrantsOf(division), int16(club))
  for ago in 1 .. pastSeasonCount:
    let place = pastSeasonsAt + uint32((ago - 1) * seasonBookSize)
    if ago == 4: memory.writeBytes(place, '\0'.repeat(seasonBookSize)) # nothing happened
    else: memory.write(place, dice.makeBook(game, club, game.season - ago))
  var fields = game.clubs[club]
  for accounts in [addr fields.accounts, addr fields.lastMonth, addr fields.thisSeason,
                   addr fields.lastSeason]:
    for amount in accounts[].mitems: amount = float(dice.roll(4) * dice.roll(900_000) - 40_000)
  memory.writeClub(club, fields)

proc keepsSeasons(pair: Pair) =
  ## Leave the seasons of the club that were put there, instead of loading those of the file.
  for player in [pair.original, pair.port]:
    player.computer.standInFor(loadSeasons, proc (computer: Computer; registers: Registers): int32 =
      0)

proc lookAround(shown: Pair; club: ClubId; where: string) =
  ## Press every button of every topic.
  var pair = shown
  pair.ignoresAnswers = true
  pair.begin(clubInfoAt, {eax: int(club)}, where)
  for topic in [1, 2, 3, 4, 5, 0]:
    pair.press(topic, where & ", topic " & $topic)
    for number in pair.port.controlNumbers:
      if number in firstChoice ..< managerControl:
        pair.press(number, where & ", topic " & $topic & ", choice " & $(number - firstChoice))
  if managerControl in pair.port.controlNumbers:
    pair.press(managerControl, where & ", manager")
    pair.press(doneControl, where & ", back from the manager")
  require pair.press(doneControl, where & ", done").isSome
  pair.compareEverything

proc lookAtFilled(club: ClubId; where: string) =
  let pair = newPair(severalManagers, proc (memory: OriginalMemory) = memory.fillHistory(club))
  pair.keepsSeasons
  pair.lookAround(club, where)

suite "the pages about what a club has done":
  test "are the original's on the first day":
    newPair(severalManagers).lookAround(arsenal, "Arsenal")

  test "are the original's when much has happened":
    for club in [arsenal, juventus, nobodysClub]: lookAtFilled(club, "club " & $int(club))

  test "are the original's for a country":
    let england = newPair(mainMenu).port.computer.memory.readGame.leagues[england].nations[0]
    lookAtFilled(england, "England")

  test "are the original's after a real season":
    if not fileExists(seasonFolder / "1998-08"): skip()
    else:
      newPair(seasonFolder / "1998-08").lookAround(arsenal, "1998-08")

  test "give a win in the July after the season the right year":
    let game = restore(mainMenu).computer.memory.readGame
    let win = ScoreRecord(occasion: Occasion(day: 12, month: 7, season: 1997), goalsFor: 3)
    for (forgetsJuly, year) in [(false, "98"), (true, "97")]:
      let text = game.describeRecord(arsenal, ClubHistory(), SeasonBook(biggestWin: win),
                                     highestWin, ofAllSeasons, forgetsJuly)
      check text.get.occasion.endsWith("Jul " & year)
