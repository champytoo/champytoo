## A club or a country with a past in which much has happened.

import std/[options, sequtils, strutils]
import host/[club_records, computer, disk, live_game, processor, slot_storage]
import io/[club_record_layouts, records]
import original_saves/[addresses, original_memory, season_reader, stored_games]
import sim/clubs/[club_records, season_books]
import sim/games except Player
import known_runs, world_days
import world/[news, record_books]
import world/worlds except Player

const
  firstSeasonAt = 0xA44976'u32.listed
  seasonsBegunAt = 0xA44978'u32.listed
  firstEntrantAt = 0x58'u32 ## in a competition
  nameCount = 20000
  quietSeason = 4 ## seasons ago nothing happened

type Dice* = object
  ## Something to make up numbers with.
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

proc makeBook*(dice: var Dice; game: Game; club: ClubId; year: int): SeasonBook =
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

func toBytes(book: SeasonBook): string =
  result = newString(seasonBookSize)
  result.writeFields(book)

func toPage(bytes: string): SeasonPage =
  var book: SeasonBook
  bytes.readFields(book)
  book.toPage

proc passSeasons*(memory: OriginalMemory; count = 4) =
  ## Let some seasons have begun before this one, or nobody hears of records.
  memory.write(seasonsBegunAt, uint8(1 + count))

proc keepBusy*(memory: OriginalMemory; club: ClubId) =
  ## Let a club have done a lot this season, and earned and spent money.
  let game = memory.readGame
  var dice = Dice(turn: 77 * int(club))
  memory.write(firstSeasonAt, uint8(game.season - 1900 - pastSeasonCount))
  memory.passSeasons(pastSeasonCount)
  let start = club.placeOf.address
  memory.write(start + thisSeasonAt, dice.makeBook(game, club, game.season))
  var best = dice.makeBook(game, club, game.season - 5)
  (best.records.crowds.biggest.occasion.day, best.records.crowds.biggest.occasion.month) = (15, 7)
  (best.records.crowds.smallest.occasion.day, best.records.crowds.smallest.occasion.month) = (16, 7)
  memory.write(start + allSeasonsAt, best) # with crowds on both sides of the end of a season
  for division in game.leagues[england].divisions: # which all together have one button
    memory.write(division.placeOf.address + firstEntrantAt, int16(club))
  var fields = game.clubs[club]
  for accounts in [addr fields.accounts, addr fields.lastMonth, addr fields.thisSeason,
                   addr fields.lastSeason]:
    for amount in accounts[].mitems: amount = float(dice.roll(4) * dice.roll(900_000) - 40_000)
  memory.writeClub(club, fields)

proc giveLongPast*(days: WorldDays; club: ClubId) =
  ## Let a club have played for more seasons than one can look at, in both games. The original has
  ## those in a file.
  template game: untyped = days.world.game
  var dice = Dice(turn: 79 * int(club))
  var past: seq[string]
  for ago in 1 .. pastSeasonCount:
    let book = if ago == quietSeason: emptyPage().toBook
               else: dice.makeBook(game, club, game.season - ago)
    past.add book.toBytes
  days.world.clubAnnals[club].past = past.mapIt(it.toPage)
  if isAlone(): return
  let disk = days.hosted.disk
  let name = clubHistories.nameIn(days.hosted.memory.readSlot)
  var contents = disk.readWritten(name)
  let start = int(club) * historySizes[clubHistories].size
  let bytes = past.join
  contents[start ..< start + bytes.len] = bytes
  disk.replaceWritten(name, contents)

proc noteBest*(days: WorldDays; club: ClubId): int =
  ## See in both games what a club has done better than ever. Returns how many pages told of it.
  let (computer, world, display) = (days.hosted, days.world, days.display)
  days.doStep("the records of " & $club,
    hosted = proc () = computer.call(noteBestAt, {eax: int(club)}),
    own = proc () =
      let news = News()
      world.noteBest(club, news)
      news.show(display))
