## What a club hears when it has set a record for all its seasons.

import std/strutils
import ../sim/[clubs, games, teams]
import ../sim/clubs/[best_seasons, club_records]
import display, languages, money, number_words, rating, round_names, wording

const titles: array[RecordKind, Text] = [
  english"Record League Position", english"Record Attendance", english"Record Low Attendance",
  english"Record Average Attendance", english"Record Win", english"Record Defeat",
  english"Record Goals In A Season", english"Record Goal Assists In A Season",
  english"Record Average Rating", english"Record Man Of Match",
  english"Record Disciplinary Points", english"Record Goals In A Match",
  english"Record Transfer Fee Received"]

func countPeople(crowd: int): string = insertSep($crowd, ',')

func nameMatch(game: Game; occasion: Occasion; form = fullForm): string =
  game.nameRound(occasion.competition, occasion.round, form)

func nameOpponent(game: Game; occasion: Occasion): string =
  game.clubs[occasion.opponent].englishLongName

func describeCrowd(game: Game; crowd: CrowdRecord; isLow: bool; record: string): string =
  let (match, opponent) = (game.nameMatch(crowd.occasion), game.nameOpponent(crowd.occasion))
  if isLow:
    tr("The attendance of {crowd} in the {match} match at home to {opponent} is a {record} low.",
       crowd = countPeople(crowd.crowd), match = match, opponent = opponent, record = record)
  else: tr("The attendance of {crowd} in the {match} match at home to {opponent} is a {record}.",
           crowd = countPeople(crowd.crowd), match = match, opponent = opponent, record = record)

func describeWin(game: Game; score: ScoreRecord; record: string): string =
  tr("The {goals}-{conceded} {match} win against {opponent} is a new {record}.",
     goals = score.goalsFor, conceded = score.goalsAgainst, match = game.nameMatch(score.occasion),
     opponent = game.nameOpponent(score.occasion), record = record)

func describeDefeat(game: Game; score: ScoreRecord; record: string): string =
  tr("The {conceded}-{goals} {match} defeat by {opponent} is a new {record}.",
     goals = score.goalsFor, conceded = score.goalsAgainst, match = game.nameMatch(score.occasion),
     opponent = game.nameOpponent(score.occasion), record = record)

func describeFeat(records: ClubRecords; feat: SeasonFeat; record, holder: string): string =
  ## What a player did so often in a season.
  let number = records.seasons[feat].number
  case feat
  of mostGoals:
    trCount(number, "{player}'s {count} goals this season is a new {record}.",
            "{player}'s {count} goals this season is a new {record}.", player = holder,
            record = record)
  of mostAssists:
    trCount(number, "{player}'s {count} goal assists this season is a new {record}.",
            "{player}'s {count} goal assists this season is a new {record}.", player = holder,
            record = record)
  of mostAwards:
    trCount(number, "{player}'s {count} man of the match awards this season is a new {record}.",
            "{player}'s {count} man of the match awards this season is a new {record}.",
            player = holder, record = record)
  of mostPoints:
    trCount(number, "{player}'s {count} disciplinary points this season is a new {record}.",
            "{player}'s {count} disciplinary points this season is a new {record}.",
            player = holder, record = record)

func describeSale(game: Game; sale: FeeRecord; record, holder: string): string =
  let (fee, club) = (shortenMoney(sale.fee), game.clubs[sale.otherClub.get].englishLongName)
  if sale.exchanges > 0:
    tr("The {fee} part exchange sale of {player} to {club} is a new {record}.", fee = fee,
       player = holder, club = club, record = record)
  else: tr("The {fee} sale of {player} to {club} is a new {record}.", fee = fee, player = holder,
           club = club, record = record)

func describe(game: Game; best: SeasonBook; kind: RecordKind; record, holder: string): string =
  ## The news, in which `record` says whose it is.
  let records = best.records
  case kind
  of finishRecord:
    tr("The {division} final position this season of {place} is a {record}.",
       division = game.competitions[best.league.division].name,
       place = ordinal(best.league.position), record = record)
  of crowdRecord: game.describeCrowd(records.crowds.biggest, isLow = false, record)
  of lowCrowdRecord: game.describeCrowd(records.crowds.smallest, isLow = true, record)
  of averageCrowdRecord:
    tr("The average home attendance this season of {crowd} is a {record}.",
       crowd = countPeople(records.crowds.sum div records.crowds.matches), record = record)
  of winRecord: game.describeWin(best.biggestWin, record)
  of defeatRecord: game.describeDefeat(best.biggestDefeat, record)
  of goalRecord: records.describeFeat(mostGoals, record, holder)
  of assistRecord: records.describeFeat(mostAssists, record, holder)
  of awardRecord: records.describeFeat(mostAwards, record, holder)
  of pointRecord: records.describeFeat(mostPoints, record, holder)
  of ratingRecord:
    let average = 100 * records.bestAverage.ratingSum div records.bestAverage.games
    tr("{player}'s average rating this season of {rating} is a new {record}.", player = holder,
       rating = describeRating(average), record = record)
  of goalsInMatchRecord:
    let (goals, occasion) = (records.goalsInMatch.goals, records.goalsInMatch.occasion)
    trCount(goals,
      "{player}'s {goals} goals in the {match} match against {opponent} is a new {record}.",
      "{player}'s {goals} goals in the {match} match against {opponent} is a new {record}.",
      player = holder, goals = numberWord(goals), match = game.nameMatch(occasion, shortForm),
      opponent = game.nameOpponent(occasion), record = record)
  of saleRecord: game.describeSale(best.dearestSale, record, holder)

func tellRecord*(game: Game; club: ClubId; best: SeasonBook; kind: RecordKind;
                 holder: string): Message =
  ## The news of a record, which `holder` may have set.
  let record = if game.isNational(club): tr("record", context = "the best that a country has done")
               else: tr"club record"
  Message(team: club, title: titles[kind].tr, text: game.describe(best, kind, record, holder))
