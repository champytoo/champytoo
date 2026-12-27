## The one place that owns the state of a game. Whoever shows it or changes it does so right here.

import ../sim/[awards, career_notes, deals, football_year, games, matches, name_book, random,
               transfers]
import annals, calendars, campaigns
export annals, awards, calendars, campaigns, games, matches, name_book, random
export career_notes except Deal
export deals, transfers
export football_year.DayPlan

type
  Desk* = object
    ## What a person has said about jobs that are free.
    applications*, refusals*: seq[ClubId]
  Trophies* = object
    ## Who has won the awards.
    seasons*: seq[AnnualAwards] ## this one first, and then those before it
    months*: MonthlyAwards
  World* = ref object
    game*: Game
    random*: Random
    plan*: DayPlan ## what the morning has found out
    calendar*: Calendar
    reports*: seq[MatchReport] ## A fixture has the number of its own, from 1.
    campaigns*: List[CompetitionId, Campaign]
    clubAnnals*: List[ClubId, ClubAnnals]
    playerAnnals*: List[PlayerId, PlayerAnnals]
    managerNotes*: List[ManagerId, seq[CareerNote]] ## the latest first
    deals*: seq[deals.Deal] ## the talks about players that are going on
    transfers*: seq[Transfer] ## of the last twelve months, as they came
    trophies*: Trophies
    desks*: List[HumanId, Desk]
    names*: NameBook
    hostGrounds*: seq[ClubId] ## where the next great competition of countries is played
    filledTeams*: seq[ClubId] ## those with players who were made up for a match or a look at them
    lastSave*: Option[Date] ## for reminding the player of the next one
    lateEntrants*: int ## how many clubs enter the English League Cup late, as they play in Europe
