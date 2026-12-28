## What a club hears when it has set a record for all its seasons.

import std/strutils
import ../sim/[clubs, games, teams]
import ../sim/clubs/[best_seasons, club_records]
import display, money, number_words, rating, round_names, wording

const
  titles: array[RecordKind, string] = [
    "Record League Position", "Record Attendance", "Record Low Attendance",
    "Record Average Attendance", "Record Win", "Record Defeat", "Record Goals In A Season",
    "Record Goal Assists In A Season", "Record Average Rating", "Record Man Of Match",
    "Record Disciplinary Points", "Record Goals In A Match", "Record Transfer Fee Received"]
  texts: array[RecordKind, string] = [
    # In the end each has `club ` for a club, and nothing for a country.
    "The $3 final position this season of $2 is a $1record.",
    "The attendance of $2 in the $3 match at home to $4 is a $1record.",
    "The attendance of $2 in the $3 match at home to $4 is a $1record low.",
    "The average home attendance this season of $2 is a $1record.",
    "The $2-$3 $4 win against $5 is a new $1record.",
    "The $2-$3 $4 defeat by $5 is a new $1record.",
    "$3's $2 goals this season is a new $1record.",
    "$3's $2 goal assists this season is a new $1record.",
    "$3's average rating this season of $2 is a new $1record.",
    "$3's $2 man of the match awards this season is a new $1record.",
    "$3's $2 disciplinary points this season is a new $1record.",
    "$5's $2 goals in the $3 match against $4 is a new $1record.",
    "The $2 $3sale of $5 to $4 is a new $1record."]

func countPeople(crowd: int): string = insertSep($crowd, ',')

func nameMatch(game: Game; occasion: Occasion; form: NameForm): seq[string] =
  ## Its competition with the round, and the opponent.
  @[game.nameRound(occasion.competition, occasion.round, form),
    game.clubs[occasion.opponent].englishLongName]

func wordsFor(game: Game; best: SeasonBook; kind: RecordKind): seq[string] =
  ## What fills the text about a record, but for its first and its last word.
  let records = best.records
  template words(record: CrowdRecord): seq[string] =
    countPeople(record.crowd) & game.nameMatch(record.occasion, fullForm)
  case kind
  of finishRecord: @[ordinal(best.league.position), game.competitions[best.league.division].name]
  of crowdRecord: words(records.crowds.biggest)
  of lowCrowdRecord: words(records.crowds.smallest)
  of averageCrowdRecord: @[countPeople(records.crowds.sum div records.crowds.matches)]
  of winRecord: $best.biggestWin.goalsFor & ($best.biggestWin.goalsAgainst &
                game.nameMatch(best.biggestWin.occasion, fullForm))
  of defeatRecord: $best.biggestDefeat.goalsAgainst & ($best.biggestDefeat.goalsFor &
                   game.nameMatch(best.biggestDefeat.occasion, fullForm))
  of goalRecord: @[$records.seasons[mostGoals].number]
  of assistRecord: @[$records.seasons[mostAssists].number]
  of awardRecord: @[$records.seasons[mostAwards].number]
  of pointRecord: @[$records.seasons[mostPoints].number]
  of ratingRecord:
    @[describeRating(100 * records.bestAverage.ratingSum div records.bestAverage.games)]
  of goalsInMatchRecord: numberWords[records.goalsInMatch.goals] &
                         game.nameMatch(records.goalsInMatch.occasion, shortForm)
  of saleRecord: @[shortenMoney(best.dearestSale.fee),
                   if best.dearestSale.exchanges > 0: "part exchange " else: "",
                   game.clubs[best.dearestSale.otherClub.get].englishLongName]

func tellRecord*(game: Game; club: ClubId; best: SeasonBook; kind: RecordKind;
                 holder: string): Message =
  ## The news of a record, which `holder` may have set.
  let start = if game.isNational(club): "" else: "club "
  Message(team: club, title: titles[kind],
          text: texts[kind] % (start & game.wordsFor(best, kind) & holder))
