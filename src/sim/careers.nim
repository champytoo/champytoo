## What a player did in each season and for each club, the latest first.

import std/options
import lists, players, transfers

type
  Arrival* = object
    ## How a player came to a club.
    kind*: TransferKind
    fee*: float
    isByTribunal*: bool ## that set the fee; also said of one who was given in exchange
    isInExchange*: bool ## he was given for another player himself
    exchanges*: int ## how many players were given for him too
  CareerSeason* = object
    ## A season, or the part of it that a player spent at one club.
    year*: int ## in which the season began
    club*: Option[ClubId] ## none if nobody knows it
    isArrival*: bool ## he came to the club then
    arrival*: Arrival ## how he came, which old records can tell of others too
    record*: PlayingRecord
  Career* = seq[CareerSeason]

const
  mostSeasons* = 30 ## what came before those is forgotten
  mostRealGoals = 10 ## of a goalkeeper, in a hundred games
  firstPossibleYear = 1901

func hasExchange*(arrival: Arrival): bool = arrival.exchanges != 0

func isLoan(season: CareerSeason): bool = season.arrival.kind == onLoan

func findOrStart(career: var Career; wanted: CareerSeason): int =
  ## The place of a season at a club, which begins now if there is none. A time on loan is one of
  ## its own.
  for i, season in career:
    if season.year == wanted.year and season.club == wanted.club and
        (season.isLoan or not wanted.isLoan):
      return i
  career.insert wanted
  if career.len > mostSeasons: career.setLen(mostSeasons)
  0

func noteSeason*(career: var Career; player: Player; year: int; arrival = none(Arrival)) =
  ## Write down what he did for the club where he plays now: all of this season's matches but those
  ## for his other clubs. If this is new, `arrival` says how he came there.
  let current = career.findOrStart(
    if player.isOnLoan:
      CareerSeason(year: year, club: player.loanClub, isArrival: true,
                   arrival: Arrival(kind: onLoan))
    else: CareerSeason(year: year, club: player.club, isArrival: arrival.isSome,
                       arrival: arrival.get(Arrival())))
  var record = player.domesticSeason + player.europeanSeason
  for i, season in career:
    if i != current and season.year == year: record = record - season.record
  career[current].record = record

func correctYears*(career: var Career; lastYear: int) =
  ## The original comes with three careers that have a slip of the pen in the last season before the
  ## game: 1900 or 2098. It was the one after the season before it.
  for i in countdown(career.high - 1, 0):
    if career[i].year notin firstPossibleYear .. lastYear: career[i].year = career[i + 1].year + 1

func sumSeason*(career: Career; year: int; teams: openArray[ClubId]): PlayingRecord =
  ## All that he has done for some clubs in the latest season, which has to be that of `year`.
  result = PlayingRecord()
  for season in career:
    if season.year != year: return
    if season.club.isSome and season.club.get in teams: result = result + season.record

func realGoals*(season: CareerSeason; player: Player): int =
  ## The goals that he scored. Some old records of goalkeepers have those that they let in instead,
  ## which do not count.
  let isGoalkeeper = player.positions[goalkeeper] > 0
  if isGoalkeeper and season.record.goals * 100 div max(1, season.record.games) >= mostRealGoals: 0
  else: season.record.goals

func countGames*(career: Career): int =
  result = 0
  for season in career: result += season.record.games

func countGoals*(career: Career; player: Player): int =
  result = 0
  for season in career: result += season.realGoals(player)
