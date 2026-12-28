## What a club or a country has to show for a season: how it ended in its league and its cups, and
## its records. The best of all seasons are kept in the same form.

import std/options
import ../[clubs, lists]
import ../competitions/rounds
import club_records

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
  SeasonBook* = object
    ## A season, or the best of all. That has no cups.
    league*: LeagueFinish
    cups*: array[mostCompetitions, CupFinish] ## by competition
    records*: ClubRecords
    biggestWin*, biggestDefeat*: ScoreRecord
    dearestPurchase*, dearestSale*: FeeRecord
