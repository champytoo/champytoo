## What is written down of the past of clubs and players.

import std/options
import ../sim/[clubs, lists]
import ../sim/clubs/[club_records, season_books]
import ../sim/competitions/[eligibility, european_points, rounds]
import ../sim/players/[careers, habits]
export careers, club_records, eligibility, european_points, habits, season_books

const
  pointYears* = 5 ## for which the points of a club in Europe count
  shownSeasons* = 15 ## on pages about the past: this one and those before it
  noYear* = 1900 ## in which a record was set that there is not yet

type
  CupRun* = object
    ## How far a club came in a cup.
    competition*: CompetitionId
    season*: Option[int]
    ending*: CupEnding
    round*: CompetitionRound ## that it went out in, or is in now, if `ending` is `lastRound`
  SeasonPage* = object
    ## The same as a `SeasonBook`, but only with the cups that the club was in. There are many.
    league*: LeagueFinish
    cups*: seq[CupRun]
    records*: ClubRecords
    biggestWin*, biggestDefeat*: ScoreRecord
    dearestPurchase*, dearestSale*: FeeRecord
  ClubAnnals* = object
    ## What the club itself knows is only there: its place in the league and its dearest transfers
    ## of this season, and how dear the dearest of all was. `record_books.nim` puts the two
    ## together.
    season*: SeasonPage ## so far
    best*: SeasonPage ## of all seasons
    past*: seq[SeasonPage] ## the seasons before this one, the latest first
    expectedPlaces*: array[mostCompetitions, int] ## what the board wants, in each division
    europeanPoints*: array[1 .. pointYears, int] ## a fifth of those of so many years ago
    europeanSeasons*: History[EuropeanSeason] ## what it has done against teams of other countries
  PlayerAnnals* = object
    habits*: Habits
    eligibilities*: Eligibilities
    career*: Career

func toPage*(book: SeasonBook): SeasonPage =
  result = SeasonPage(league: book.league, records: book.records, biggestWin: book.biggestWin,
                      biggestDefeat: book.biggestDefeat, dearestPurchase: book.dearestPurchase,
                      dearestSale: book.dearestSale)
  for number, cup in book.cups:
    if cup.season.isNone and cup.ending == noEnding: continue
    var run = CupRun(competition: CompetitionId(number), season: cup.season, ending: cup.ending)
    if cup.ending == lastRound: run.round = cup.round
    result.cups.add run

func toFinish(run: CupRun): CupFinish =
  case run.ending
  of lastRound: CupFinish(season: run.season, ending: lastRound, round: run.round)
  of noEnding: CupFinish(season: run.season, ending: noEnding)
  of runnersUp: CupFinish(season: run.season, ending: runnersUp)
  of winners: CupFinish(season: run.season, ending: winners)

func toBook*(page: SeasonPage): SeasonBook =
  result = SeasonBook(league: page.league, records: page.records, biggestWin: page.biggestWin,
                      biggestDefeat: page.biggestDefeat, dearestPurchase: page.dearestPurchase,
                      dearestSale: page.dearestSale)
  for run in page.cups: result.cups[int(run.competition)] = run.toFinish

func progressIn*(page: SeasonPage; competition: CompetitionId): Progress =
  ## How far a club has come in a cup so far.
  for run in page.cups:
    if run.competition == competition: return Progress(season: run.season, round: run.round)
  Progress()

func note*(page: var SeasonPage; competition: CompetitionId; progress: Progress) =
  ## A club has come to another round of a cup. The first of all have no name.
  var book = page.toBook
  book.cups[int(competition)] =
    if progress.round.stage == noStage: CupFinish(season: progress.season, ending: noEnding)
    else: CupFinish(season: progress.season, ending: lastRound, round: CompetitionRound(
      stage: progress.round.stage, leg: progress.round.leg))
  page = book.toPage

func leaveToClub*(annals: var ClubAnnals) =
  ## Forget what the club itself knows.
  template season: untyped = annals.season
  (season.league.season, season.league.division, season.league.position) =
    (none(int), CompetitionId(0), 0)
  (season.dearestPurchase, season.dearestSale) = (FeeRecord(), FeeRecord())
  annals.best.dearestPurchase.fee = 0

func emptyPage*(): SeasonPage =
  ## A season without any records so far.
  let never = Occasion(season: noYear)
  let noCrowd = CrowdRecord(occasion: never)
  result.records = ClubRecords(
    crowds: Crowds(biggest: noCrowd, smallest: noCrowd, season: noYear),
    bestAverage: AverageRecord(season: noYear), goalsInMatch: MatchRecord(occasion: never))
  for record in result.records.seasons.mitems: record.season = noYear
  result.biggestWin.occasion = never
  result.biggestDefeat.occasion = never
