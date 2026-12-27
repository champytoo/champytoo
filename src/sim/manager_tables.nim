## Which managers are the best, and whose job is in danger.

import std/options
import games, swap_sorting, teams

type
  ManagerTableKind* = enum
    byReputation, byPoints, byDanger
  Job* = object
    ## How well a manager sits at a team.
    security*: int ## how content the board is, up to 5000
    demands*: int ## how content it wants to be
  TableRow* = object
    manager*: Option[ManagerId]
    club*, nationalTeam*: Option[ClubId]
    value*: int ## what the table is sorted by
  BestManager* = object
    ## A place in the hall of fame.
    name*, club*: string
    points*: int

const
  comfortable = 3000 ## a manager who is more secure than this is no news
  freeJob = 10000 ## comes before all that are in danger

func sortByValue(rows: var seq[TableRow]) =
  rows.sortBySwapping(func (one, other: TableRow): bool = one.value > other.value)

func rankManagers*(game: Game; kind: range[byReputation .. byPoints]): seq[TableRow] =
  ## All managers, or those with points, the best first.
  for id, manager in game.managers:
    let value = if kind == byReputation: manager.reputation else: manager.points
    if kind == byReputation or value != 0:
      result.add TableRow(manager: some(id), club: manager.club,
                          nationalTeam: manager.nationalTeam, value: value)
  result.sortByValue

func isInNews(game: Game; id: ClubId): bool =
  ## Can its job be in the news?
  let club = game.clubs[id]
  game.isPlayed(id) and not club.isReserveTeam and not club.isUnder21

func listTeamsInNews*(game: Game): seq[ClubId] =
  for id in game.clubs.ids:
    if game.isInNews(id): result.add id

func rankJobs*(game: Game; teams: seq[ClubId]; jobs: seq[Option[Job]]): seq[TableRow] =
  ## The jobs of these teams that are free, and those that may soon be.
  for i, job in jobs:
    if job.isSome and job.get.security >= comfortable: continue
    let value = if job.isSome: job.get.demands - job.get.security else: freeJob
    result.add TableRow(manager: game.clubs[teams[i]].manager, club: some(teams[i]), value: value)
  result.sortByValue

func isHuman*(game: Game; row: TableRow; kind: ManagerTableKind): bool =
  ## Is it about one of the people who play? One on holiday has no job to lose.
  case kind
  of byReputation, byPoints: game.managers[row.manager.get].human.isSome
  of byDanger: game.isLedByHuman(row.club.get)

func rankBest*(best, others: seq[BestManager]): seq[BestManager] =
  ## The hall of fame, with those others who have earned a place in it. It does not grow.
  result = best
  for manager in others:
    if manager.points <= result[^1].points: continue
    result[^1] = manager
    result.sortBySwapping(func (one, other: BestManager): bool = one.points > other.points)
