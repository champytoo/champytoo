## The one place that owns the state of a game. Whoever shows it or changes it does so right here.

import ../sim/[football_year, games, name_book, random]
import ../sim/competitions/awards
import ../sim/managers/career_notes
import ../sim/matches/[contests, matches]
import ../sim/transfers/[deals, transfers]
import annals, calendars, campaigns
export annals, awards, calendars, campaigns, games, matches, name_book, random
export career_notes except Deal
export deals, transfers
export football_year.DayPlan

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
    europeanRanking*: seq[RankedCountry] ## of this season, the best first
    hostGrounds*: seq[ClubId] ## where the next great competition of countries is played
    lastSave*: Option[Date] ## for reminding the player of the next one
    lateEntrants*: int ## how many clubs enter the English League Cup late, as they play in Europe
