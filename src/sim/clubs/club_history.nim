## What a club or a country has done in the last seasons, and which part of that its pages show.

import std/[options, tables]
import ../games
import ../competitions/competition_ranks
import best_seasons, club_records
export club_records, season_books, tables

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
