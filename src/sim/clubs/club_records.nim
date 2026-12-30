## The records of clubs: what each has to show for a season, and the best that it ever did.

import std/options
import ../[clubs, lists, teams]
import ../competitions/rounds
import ../matches/[contests, season_counts]
import ../teams/squads

# --- Club records ---
# The records of a club in a season or of all seasons: its crowds, and the best that a player did
# for it.

type
  Occasion* = object
    ## The match in which a record was set. The season is the year in which it began.
    day*, month*, season*: int
    competition*: CompetitionId
    round*: int
    opponent*: ClubId
  CrowdRecord* = object
    occasion*: Occasion
    crowd*: int ## 0 before the first match
  Crowds* = object
    ## At home.
    biggest*, smallest*: CrowdRecord
    season*: int ## of the next two
    matches*, sum*: int
  Holder = Option[PlayerId]
    ## Who set a record; none if it was before this match, as then only his name is known.
  HolderNames* = object
    ## The names of a holder, as numbers in the list of all names, which stay when he has retired.
    first*, second*: int
  SeasonRecord* = object
    ## What somebody did in all matches of a season.
    season*, number*: int
    holder*: Holder
    names*: HolderNames ## of the holder before this match, as in the other records
  SeasonFeat* = enum
    mostGoals, mostAssists, mostAwards, mostPoints
  AverageRecord* = object
    season*, games*, ratingSum*: int
    holder*: Holder
    names*: HolderNames
  MatchRecord* = object
    ## What somebody did in one match.
    occasion*: Occasion
    ground*: ClubId
    goals*: int
    holder*: Holder
    names*: HolderNames
  ClubRecords* = object
    crowds*: Crowds
    seasons*: array[SeasonFeat, SeasonRecord]
    bestAverage*: AverageRecord
    goalsInMatch*: MatchRecord

func pointsForCards*(record: PlayingRecord): int =
  ## The disciplinary points of a player for his country or in Europe, where nobody counts them
  ## match by match.
  const (perYellow, perRed) = (5, 10)
  perYellow * record.yellowCards + perRed * record.redCards

func occasionFor(contest: Contest; side: MatchSide): Occasion =
  let today = contest.game.today.get
  Occasion(day: today.day, month: today.month, season: contest.game.season,
           competition: contest.match.competition.get, round: contest.match.round,
           opponent: contest.team(side.other).club.get)

func noteCrowd*(crowds: var Crowds; contest: Contest) =
  ## Remember how many came to a match at home.
  let crowd = contest.match.attendance
  let now = CrowdRecord(occasion: contest.occasionFor(homeSide), crowd: crowd)
  if crowd > crowds.biggest.crowd: crowds.biggest = now
  if crowds.smallest.crowd == 0 or crowd < crowds.smallest.crowd: crowds.smallest = now
  crowds.season = contest.game.season
  inc crowds.matches
  crowds.sum += crowd

func seasonFor(player: Player; isNational: bool): PlayingRecord =
  (if isNational: player.nationalSeason else: player.season)

func countPoints(player: Player; isNational: bool): int =
  ## The disciplinary points of a player.
  if isNational: player.nationalSeason.pointsForCards else: player.season.discipline

func note(records: var ClubRecords; feat: SeasonFeat; number: int; player: PlayerId; season: int) =
  if number > records.seasons[feat].number:
    records.seasons[feat] = SeasonRecord(season: season, number: number, holder: some(player))

func notePerformance*(records: var ClubRecords; contest: Contest; performance: Performance) =
  ## See if a player has set a record.
  let isNational = contest.game.isNational(contest.team(performance.side).club.get)
  template player: untyped = contest.playerOf(performance)
  let record = player.seasonFor(isNational)
  let season = contest.game.season
  records.note(mostGoals, record.goals, performance.player, season)
  records.note(mostAssists, record.assists, performance.player, season)
  records.note(mostPoints, player.countPoints(isNational), performance.player, season)
  let goals = contest.appearanceOf(performance).goals
  if goals > records.goalsInMatch.goals:
    records.goalsInMatch = MatchRecord(occasion: contest.occasionFor(performance.side),
                                       ground: contest.match.venue, goals: goals,
                                       holder: some(performance.player))

func noteBest*(records: var ClubRecords; contest: Contest; performance: Performance) =
  ## See if the man of the match has been that most often.
  let isNational = contest.game.isNational(contest.team(performance.side).club.get)
  records.note(mostAwards, contest.playerOf(performance).seasonFor(isNational).bestMan,
               performance.player, contest.game.season)

func noteAverages*(records: var ClubRecords; contest: Contest; side: MatchSide) =
  ## Who has the best average rating of those who have played in more than a third of the matches.
  let id = contest.team(side).club.get
  let isNational = contest.game.isNational(id)
  template club: untyped = contest.game.clubs[id]
  template best: untyped = records.bestAverage
  (best.games, best.ratingSum) = (1, 0)
  for player in club.squadPlayers:
    let record = contest.game.players[player].seasonFor(isNational)
    if record.games > club.matchesPlayed div 3 and
        100 * record.ratingSum div record.games > 100 * best.ratingSum div best.games:
      best = AverageRecord(season: contest.game.season, games: record.games,
                           ratingSum: record.ratingSum, holder: some(player))

# --- Season books ---
# What a club or a country has to show for a season: how it ended in its league and its cups, and
# its records. The best of all seasons are kept in the same form.

type
  LeagueFinish* = object
    ## How it stood in its league at the end.
    season*: Option[int] ## the year in which it began; none if there was no end yet
    division*: CompetitionId ## 0 for a league that the game has no other record of
    position*: int ## 0 if it is not known, as for the other numbers
    played*, won*, drawn*, lost*: int
    goalsFor*, goalsAgainst*, points*: int
  CupEnding* = enum
    noEnding, lastRound, runnersUp, winners
  CupFinish* = object
    ## How far it came in a cup.
    season*: Option[int] ## none if it did not take part
    case ending*: CupEnding
    of lastRound: round*: CompetitionRound ## that it went out in, or is in now
    of noEnding, runnersUp, winners: discard
  ScoreRecord* = object
    ## The highest win or defeat.
    occasion*: Occasion ## in the first year if there was none
    goalsFor*, goalsAgainst*: int
    ground*: ClubId
  Goals = tuple[most, least: int]
    ## Those of the winner and of the loser.
  SeasonBook* = object
    ## A season, or the best of all. That has no cups.
    league*: LeagueFinish
    cups*: array[mostCompetitions, CupFinish] ## by competition
    records*: ClubRecords
    biggestWin*, biggestDefeat*: ScoreRecord
    dearestPurchase*, dearestSale*: FeeRecord

func asWin*(score: ScoreRecord): Goals = (score.goalsFor, score.goalsAgainst)

func asDefeat*(score: ScoreRecord): Goals = (score.goalsAgainst, score.goalsFor)

func isBeyond*(score, best: Goals): bool =
  ## Is it a clearer result, or as clear with more goals?
  let (margin, bestMargin) = (score.most - score.least, best.most - best.least)
  margin > bestMargin or margin == bestMargin and score.most > best.most
