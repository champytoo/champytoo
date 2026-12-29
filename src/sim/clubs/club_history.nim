## What clubs have done in all their seasons, and what goes down among their best.

import std/[options, tables]
import ../[clubs, games]
import ../competitions/competition_ranks
import club_records

export club_records, tables

# --- Best seasons ---
# What of a season goes down among the best that a club ever did.

type
  RecordKind* = enum
    ## What a club can hear about, in this order.
    finishRecord, crowdRecord, lowCrowdRecord, averageCrowdRecord, winRecord, defeatRecord
    goalRecord, assistRecord, ratingRecord, awardRecord, pointRecord, goalsInMatchRecord
    saleRecord
  SeasonFacts* = object
    ## What the books do not say of a season.
    isOver*: bool ## for this club: it has no more matches
    matchesPlayed*: int

const
  featRecords: array[SeasonFeat, RecordKind] = [goalRecord, assistRecord, awardRecord, pointRecord]
  divisionStep = 100 ## a place in a division is better than any in the one below

func rank(finish: LeagueFinish): int = divisionStep * int(finish.division) + finish.position

func average(crowds: Crowds): int = crowds.sum div crowds.matches

func rating(record: AverageRecord): int = 100 * record.ratingSum div record.games

func isBeyond(score, best: tuple[most, least: int]): bool =
  ## Is it a clearer result, or as clear with more goals?
  let (margin, bestMargin) = (score.most - score.least, best.most - best.least)
  margin > bestMargin or margin == bestMargin and score.most > best.most

func isOtherHolder(record, best: SeasonRecord | AverageRecord): bool =
  ## Nobody has to hear that who holds a record has improved it.
  record.season != best.season or record.names != best.names

func noteFinish(best: var SeasonBook; season: SeasonBook; news: var set[RecordKind]) =
  if season.league.season.isNone: return
  if int(best.league.division) == 0 or season.league.rank < best.league.rank:
    best.league = season.league
    news.incl finishRecord

func noteCrowds(best: var Crowds; season: Crowds; isOver: bool; news: var set[RecordKind]) =
  if season.biggest.crowd > best.biggest.crowd:
    best.biggest = season.biggest
    news.incl crowdRecord
  if season.smallest.crowd != 0 and
      (best.smallest.crowd == 0 or season.smallest.crowd < best.smallest.crowd):
    best.smallest = season.smallest
    news.incl lowCrowdRecord
  if isOver and season.matches > 0 and (best.matches == 0 or season.average > best.average):
    (best.season, best.matches, best.sum) = (season.season, season.matches, season.sum)
    news.incl averageCrowdRecord

func noteScores(best: var SeasonBook; season: SeasonBook; news: var set[RecordKind]) =
  func won(score: ScoreRecord): (int, int) = (score.goalsFor, score.goalsAgainst)
  func lost(score: ScoreRecord): (int, int) = (score.goalsAgainst, score.goalsFor)
  if season.biggestWin.won.isBeyond(best.biggestWin.won):
    best.biggestWin = season.biggestWin
    news.incl winRecord
  if season.biggestDefeat.lost.isBeyond(best.biggestDefeat.lost):
    best.biggestDefeat = season.biggestDefeat
    news.incl defeatRecord

func noteFeats(best: var ClubRecords; season: ClubRecords; facts: SeasonFacts;
               news: var set[RecordKind]) =
  for feat, record in season.seasons:
    if record.number <= best.seasons[feat].number: continue
    if record.isOtherHolder(best.seasons[feat]): news.incl featRecords[feat]
    best.seasons[feat] = record
  let record = season.bestAverage
  if facts.isOver and record.games > facts.matchesPlayed div 3 and
      (best.bestAverage.games == 0 or record.rating > best.bestAverage.rating):
    if record.isOtherHolder(best.bestAverage): news.incl ratingRecord
    best.bestAverage = record
  if season.goalsInMatch.goals > best.goalsInMatch.goals:
    best.goalsInMatch = season.goalsInMatch
    news.incl goalsInMatchRecord

func noteFee(best: var FeeRecord; season: FeeRecord): bool {.discardable.} =
  ## Is a transfer of the season dearer than all before?
  result = season.fee > best.fee
  if result:
    let newClub = best.newClub # which nobody notes for a club
    best = season
    best.newClub = newClub

func note*(best: var SeasonBook; season: SeasonBook; facts: SeasonFacts): set[RecordKind] =
  ## Let a season improve the best of all. Returns what is new; the club need not hear of the
  ## dearest purchase.
  if facts.isOver: best.noteFinish(season, result)
  best.records.crowds.noteCrowds(season.records.crowds, facts.isOver, result)
  best.noteScores(season, result)
  best.records.noteFeats(season.records, facts, result)
  best.dearestPurchase.noteFee(season.dearestPurchase)
  if best.dearestSale.noteFee(season.dearestSale): result.incl saleRecord

func holderOf*(book: SeasonBook; kind: RecordKind): Option[HolderNames] =
  ## Who holds a record, if it is one of a player.
  case kind
  of finishRecord, crowdRecord, lowCrowdRecord, averageCrowdRecord, winRecord, defeatRecord:
    none(HolderNames)
  of goalRecord: some(book.records.seasons[mostGoals].names)
  of assistRecord: some(book.records.seasons[mostAssists].names)
  of awardRecord: some(book.records.seasons[mostAwards].names)
  of pointRecord: some(book.records.seasons[mostPoints].names)
  of ratingRecord: some(book.records.bestAverage.names)
  of goalsInMatchRecord: some(book.records.goalsInMatch.names)
  of saleRecord:
    some(HolderNames(first: book.dearestSale.firstName, second: book.dearestSale.secondName))

# --- Club history ---
# What a club or a country has done in the last seasons, and which part of that its pages show.

type
  ClubRecord* = enum
    ## The records of a season and of all seasons, in the order of the pages.
    highestCrowd, lowestCrowd, averageCrowd, highestWin, highestDefeat, goalsInSeason,
    assistsInSeason, averageRating, awardsInSeason, pointsInSeason, goalsInOneMatch,
    feePaid, feeReceived
  ClubHistory* = object
    seasons*: seq[SeasonBook] ## from this one back
    best*: SeasonBook ## of all seasons
    entered*: seq[CompetitionId] ## that it is in now
    names*: Table[int, string] ## of those who hold a record, by their numbers

const
  feats: array[goalsInSeason .. pointsInSeason, Option[SeasonFeat]] = [
    some(mostGoals), some(mostAssists), none(SeasonFeat), some(mostAwards), some(mostPoints)]

func feat*(record: ClubRecord): Option[SeasonFeat] =
  ## What somebody did all season long, if it is such a record.
  if record in {goalsInSeason .. pointsInSeason}: feats[record] else: none(SeasonFeat)

func namesOf*(record: FeeRecord): HolderNames =
  HolderNames(first: record.firstName, second: record.secondName)

iterator holders*(book: SeasonBook): HolderNames =
  ## The names of all who hold a record.
  for record in book.records.seasons: yield record.names
  yield book.records.bestAverage.names
  yield book.records.goalsInMatch.names
  yield book.dearestPurchase.namesOf
  yield book.dearestSale.namesOf

func nameHolder*(history: ClubHistory; names: HolderNames): string =
  let (first, second) = (history.names[names.first], history.names[names.second])
  if first == "": second else: first & " " & second

func profit*(accounts: Accounts): float =
  ## What was earned in a time, less what was spent.
  result = 0.0
  for account, amount in accounts:
    case account
    of seasonTickets, gateReceipts, prizeMoney, playerSales, otherIncome: result += amount
    of playerWages, playerBonuses, playerPurchases, otherCosts: result -= amount
    of unusedAccount: discard

func balance*(club: Club): float = club.cash + club.accounts.profit
  ## The money that a club has now.

func listCompetitions*(game: Game; history: ClubHistory): seq[CompetitionId] =
  ## Those that the club is in or was in during the last seasons. One league stands for all.
  var hasLeague = false
  result = @[]
  for id, competition in game.competitions:
    if game.isPlayoff(id, 0) or id in game.friendlies: continue
    if id in [game.famous[worldCupQualifiers], game.famous[europeanQualifiers]]: continue
    let isLeague = competition.kind == league
    var isListed = id in history.entered and not (isLeague and hasLeague)
    for season in history.seasons:
      if season.cups[int(id)].season.isSome: isListed = true
    if isListed:
      result.add id
      if isLeague: hasLeague = true
