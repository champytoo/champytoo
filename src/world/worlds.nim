## The one place that owns the state of a game: its clubs and people, matches, tables and past.

import std/options
from ../io/stored_values import Stored, StoredRow, `==`, `[]`, add, inBytes, items, len, value
import ../sim/[calendar, clubs, football_year, games, lists, name_book, random]
import ../sim/clubs/club_records
import ../sim/competitions/[awards, cup_draws, european_cups, fixtures, rounds, standings, tables]
import ../sim/managers/career_notes
import ../sim/matches/[contests, matches, permits]
import ../sim/players/[careers, habits]
import ../sim/transfers/[deals, transfers]

export rounds, cup_draws, tables
export fixtures
export careers, club_records, permits, european_cups, habits
export awards, games, matches, name_book, random
export career_notes except Deal
export deals, transfers
export football_year.DayPlan
export stored_values.Stored, stored_values.StoredRow, stored_values.`==`, stored_values.`[]`
export stored_values.add, stored_values.inBytes, stored_values.items, stored_values.len
export stored_values.value

# --- Campaigns ---
# How a competition stands: who takes part, the tables or the draw, and who has won it before.

type
  Campaign* = object
    entrants*: seq[ClubId]
    tables*: seq[LeagueTable] ## one for each group
    draw*: seq[Tie]
      ## A line for each team that is left. The first half has the pairs of this round, and is the
      ## draw of the next one.
    entered*: int ## how many of the entrants have come into the draw so far
    seeds*: seq[Seed]
    losers*: seq[ClubId] ## of the semi-finals, where they play for the third place
    finals*: seq[PastFinal] ## the latest first
    photo*: string ## the name of its file; empty if any will do
    pointMoney*, winnerMoney*: float ## for each point, and for the winner

func ties*(campaign: Campaign): seq[Tie] =
  ## Who plays whom in this round.
  campaign.draw[0 ..< campaign.draw.len div 2]

func contenders*(campaign: Campaign): seq[Contender] =
  ## Who waits to be drawn. Each is where the tie was that it comes from.
  result = @[]
  for tie in campaign.draw: result.add tie.keepDrawn

func countTeamsLeft*(campaign: Campaign): int =
  ## Those that are in the draw or have yet to enter it.
  campaign.entrants.len - campaign.entered + campaign.draw.len

func hasInRound*(campaign: Campaign; club: ClubId; competition: Competition): bool =
  ## Is a club in the current round of a cup?
  campaign.draw.hasInRound(competition, club)

func findPlace*(campaign: Campaign; team: ClubId): Option[tuple[group, place: int]] =
  ## Where a team is in the tables, both from 0.
  for group, table in campaign.tables:
    for place, line in table.lines:
      if line.club == team: return some((group, place))
  none(tuple[group, place: int])

# --- Calendars ---
# The matches of a season, day by day. The calendar has room for one season, so it does not matter
# in which year a day is.

type
  CalendarDay = object
    fixtures*: seq[Fixture] ## each knows its place here
    uses*: array[mostCompetitions, LeagueUse] ## what the day is to each division
  Calendar* = object
    days*: array[1 .. 12, array[1 .. 31, CalendarDay]] ## by month

template at(calendar: Calendar; date: Date): untyped = calendar.days[date.month][date.day]

func fixturesOn*(calendar: Calendar; date: Date; club = none(ClubId)): seq[Fixture] =
  ## The matches of a day, all or those of one club.
  if club.isNone: return calendar.at(date).fixtures
  result = @[]
  for fixture in calendar.at(date).fixtures:
    if club.get in fixture.teams: result.add fixture

func isEmpty*(calendar: Calendar): bool =
  ## Is there no match, as before the first season has begun?
  for month in calendar.days:
    for day in month:
      if day.fixtures.len > 0: return false
  true

func useOf*(calendar: Calendar; date: Date; division: CompetitionId): LeagueUse =
  calendar.at(date).uses[int(division)]

func setUse*(calendar: var Calendar; date: Date; division: CompetitionId; use: LeagueUse) =
  calendar.at(date).uses[int(division)] = use

func number(day: var CalendarDay) =
  for place, fixture in day.fixtures.mpairs: fixture.place = place

func add*(calendar: var Calendar; fixture: Fixture) =
  ## Put a match behind the others of its day.
  calendar.at(fixture.date).fixtures.add fixture
  calendar.at(fixture.date).number

func change*(calendar: var Calendar; fixture: Fixture) =
  ## Keep what is new about a match that stays on its day.
  calendar.at(fixture.date).fixtures[fixture.place] = fixture

func remove*(calendar: var Calendar; date: Date; place: int) =
  ## Take a match off its day. The last one takes its place.
  calendar.at(date).fixtures.del place
  calendar.at(date).number

func order*(calendar: var Calendar; date: Date; order: seq[int]) =
  ## Give the matches of a day another order: first the one that is at the first of these places.
  let before = calendar.at(date).fixtures
  for place, old in order: calendar.at(date).fixtures[place] = before[old]
  calendar.at(date).number

# --- Annals ---
# What is written down of the past of clubs and players.

const
  pointYears* = 5 ## for which the points of a club in Europe count
  noYear* = 1900 ## in which a record was set that there is not yet

type
  CupRun = object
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
    past*: seq[Stored[SeasonPage]] ## the seasons before this one, the latest first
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

# --- Worlds ---
# All of it together. Whoever shows a game or changes it does so right here.

type
  Desk* = object
    ## What a person has said about jobs that are free.
    applications*, refusals*: seq[ClubId]
  RankedCountry* = object
    country*: ClubId
    places*: int ## for its clubs in the UEFA Cup
  Trophies* = object
    ## Who has won the awards.
    seasons*: seq[AnnualAwards] ## this one first, and then those before it
    months*: MonthlyAwards
  Guest* = object
    ## A player who is made up for a team that has too few, only for a while.
    id*: PlayerId ## behind those of all others
    player*: Player
  CurrentMatch* = object
    ## The match that is played now, or was played last.
    match*: Match
    names*: array[MatchSide, array[1 .. shirtCount, ReportedName]] ## at the last rating
    skills*: array[MatchSide, array[1 .. shirtCount, TaskSkills]]
    skilledPlaces*: array[MatchSide, array[1 .. shirtCount, Option[int]]] ## as in a `Contest`
  World* = ref object
    game*: Game
    random*: Random
    plan*: DayPlan ## what the morning has found out
    calendar*: Calendar
    current*: CurrentMatch
    guests*: seq[Guest]
    formerGuests*: seq[Guest]
      ## those who are gone, until others get their numbers: reports still lead to them
    filledTeams*: seq[ClubId] ## those that the guests are for, or that needed none
    campaigns*: List[CompetitionId, Campaign]
    clubAnnals*: List[ClubId, ClubAnnals]
    playerAnnals*: List[PlayerId, PlayerAnnals]
    managerNotes*: List[ManagerId, seq[CareerNote]] ## the latest first
    deals*: seq[deals.Deal] ## the talks about players that are going on
    transfers*: seq[Transfer] ## of the last twelve months, as they came
    pastTransfers*: StoredRow[PastTransfer]
      ## the older ones, and all those of players who are not in the game any more
    trophies*: Trophies
    pastMonths*: seq[SeasonMonths] ## the managers of the month before this season, the latest first
    desks*: List[HumanId, Desk]
    names*: NameBook
    europeanRanking*: seq[RankedCountry] ## of this season, the best first
    hostGrounds*: seq[ClubId] ## where the next great competition of countries is played
    lastSave*: Option[Date] ## for reminding the player of the next one
    lateEntrants*: int ## how many clubs enter the English League Cup late, as they play in Europe
    reportsBefore*: List[PlayerId, int]
      ## how many reports there were when somebody left the game, and others got his number
    reports*: StoredRow[MatchReport]
      ## A fixture has the number of its own, from 1. `readReport` reads them.

# While the rules of a match or of the market work, they have the game, see `lendGame` in
# bookkeeping.nim. Then the world has an empty one. An index into that fails at once, but its
# message would not say why, and a loop would only find nobody.

func isLent*(world: World): bool = world.game.clubs.len == 0 and world.clubAnnals.len > 0
  ## Do rules have the game right now?

func needGame*(world: World) =
  ## Stop with a message that names the mistake if the game is not here.
  doAssert not world.isLent, "The rules of a match or of the market have borrowed the game of " &
    "this world. Use theirs, or take it back first."
