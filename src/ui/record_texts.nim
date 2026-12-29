## The records of clubs as text: what was done, and when.

import std/[options, strutils]
import ../sim/games
import ../sim/clubs/[club_history, home_grounds]
import languages, money, months, rating, round_names, wording

type
  RecordSpan* = enum
    ofSeason, ofAllSeasons
  RecordText* = object
    what*, occasion*: string

const
  indent = "  "
  lastMonthOfSeason = 7
  lastDayOfSeason = 15 ## of that month

func separate(number: int): string = insertSep($number, ',')

func describeTime(day, month, year: int; span: RecordSpan): string =
  ## The day of this season, or the month with its year.
  let (ofMonth, ofYear) = case span
                          of ofSeason: (ordinalDay(day), "")
                          of ofAllSeasons: ("", describeYear(year))
  [ofMonth, shortMonthName(month), ofYear].join(" ")

func yearOf(occasion: Occasion; forgetsJuly: bool): int =
  ## The year of a match. The original forgot for some records that a season can go on in July, as
  ## with a World Cup.
  let isSecondYear = occasion.month < lastMonthOfSeason or
    occasion.month == lastMonthOfSeason and occasion.day <= lastDayOfSeason and not forgetsJuly
  occasion.season + ord(isSecondYear)

func describe(game: Game; occasion: Occasion; span: RecordSpan; forgetsJuly = false): string =
  ## The round and the time of a match.
  tr("{round} / {date}",
     round = game.nameRound(occasion.competition, occasion.round, shortForm),
     date = describeTime(occasion.day, occasion.month, occasion.yearOf(forgetsJuly), span))

func describeSpan(season: int; span: RecordSpan): string =
  ## When something was done all season long, which does not have to be said on a page of seasons.
  case span
  of ofSeason: ""
  of ofAllSeasons: describeSeason(season)

func nameOpponent(game: Game; club, opponent, ground: ClubId): string =
  ## With a letter for whose ground it was.
  let place = if game.isAtHome(club, ground): "H"
              elif game.isAtHome(opponent, ground): "A"
              else: "N"
  tr("v {opponent} ({ground})", opponent = game.clubs[opponent].englishShortName, ground = place)

func describe(game: Game; crowd: CrowdRecord; span: RecordSpan): RecordText =
  RecordText(what: tr("{crowd} v {opponent}", crowd = separate(crowd.crowd),
                      opponent = game.clubs[crowd.occasion.opponent].englishShortName),
             occasion: game.describe(crowd.occasion, span))

func describe(game: Game; club: ClubId; score: ScoreRecord; span: RecordSpan;
              forgetsJuly: bool): RecordText =
  RecordText(what: $score.goalsFor & "-" & $score.goalsAgainst & " " &
                   game.nameOpponent(club, score.occasion.opponent, score.ground),
             occasion: game.describe(score.occasion, span, forgetsJuly))

func describe(game: Game; history: ClubHistory; record: FeeRecord; isSale: bool;
              span: RecordSpan): RecordText =
  let fee = describePrice(record.fee) & (if record.tribunals > 0: "T" else: "") &
    (if record.exchanges > 0: " p/x" else: "")
  let day = record.date.get
  let date = describeTime(day.day, day.month, day.year, span)
  let club = game.clubs[record.otherClub.get].englishShortName
  RecordText(what: tr("{fee} - for {player}", fee = fee,
                      player = history.nameHolder(record.namesOf)),
             occasion: if isSale: tr("To {club} / {date}", club = club, date = date)
                       else: tr("From {club} / {date}", club = club, date = date))

func isSet(book: SeasonBook; record: ClubRecord): bool =
  ## Is there such a record yet? Without one, its year is the first one that the game knows.
  const noYear = 1900
  case record
  of highestCrowd: book.records.crowds.biggest.occasion.season != noYear
  of lowestCrowd: book.records.crowds.smallest.occasion.season != noYear
  of averageCrowd: book.records.crowds.season != noYear
  of highestWin: book.biggestWin.occasion.season != noYear
  of highestDefeat: book.biggestDefeat.occasion.season != noYear
  of averageRating: book.records.bestAverage.season != noYear
  of goalsInSeason, assistsInSeason, awardsInSeason, pointsInSeason:
    book.records.seasons[record.feat.get].season != noYear
  of goalsInOneMatch: book.records.goalsInMatch.occasion.season != noYear
  of feePaid: book.dearestPurchase.date.isSome
  of feeReceived: book.dearestSale.date.isSome

func describeSet(game: Game; club: ClubId; history: ClubHistory; book: SeasonBook;
                 record: ClubRecord; span: RecordSpan; forgetsJuly: bool): RecordText =
  template records: untyped = book.records
  case record
  of highestCrowd: result = game.describe(records.crowds.biggest, span)
  of lowestCrowd: result = game.describe(records.crowds.smallest, span)
  of averageCrowd:
    result = RecordText(what: separate(records.crowds.sum div records.crowds.matches),
                        occasion: describeSpan(records.crowds.season, span))
  of highestWin: result = game.describe(club, book.biggestWin, span, forgetsJuly)
  of highestDefeat: result = game.describe(club, book.biggestDefeat, span, forgetsJuly)
  of goalsInSeason, assistsInSeason, awardsInSeason, pointsInSeason:
    let feat = records.seasons[record.feat.get]
    result = RecordText(what: $feat.number & " - " & history.nameHolder(feat.names),
                        occasion: describeSpan(feat.season, span))
  of averageRating:
    let best = records.bestAverage
    result = RecordText(what: describeRating(100 * best.ratingSum div best.games) & " - " &
                              history.nameHolder(best.names),
                        occasion: describeSpan(best.season, span))
  of goalsInOneMatch:
    let goals = records.goalsInMatch
    result = RecordText(what: $goals.goals & " - " & history.nameHolder(goals.names) & " " &
                              game.nameOpponent(club, goals.occasion.opponent, goals.ground),
                        occasion: game.describe(goals.occasion, span, forgetsJuly))
  of feePaid: result = game.describe(history, book.dearestPurchase, isSale = false, span)
  of feeReceived: result = game.describe(history, book.dearestSale, isSale = true, span)

func describeRecord*(game: Game; club: ClubId; history: ClubHistory; book: SeasonBook;
                     record: ClubRecord; span: RecordSpan; forgetsJuly = false):
                     Option[RecordText] =
  ## One of the records in a book, if it is set.
  if not book.isSet(record): return
  let text = game.describeSet(club, history, book, record, span, forgetsJuly)
  some(RecordText(what: indent & text.what, occasion: indent & text.occasion))
