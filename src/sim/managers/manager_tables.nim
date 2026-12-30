## Which managers are the best, and whose job is in danger.

import std/options
import ../[bugs, games, lists, teams]
import boards

type
  ManagerTableKind* = enum
    byReputation, byPoints, byDanger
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
  famousPlaces = 30 ## in the hall of fame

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
  template club: untyped = game.clubs[id]
  game.isPlayed(id) and not club.isReserveTeam and not club.isUnder21

func rankJobs*(game: Game; kept: set[Bug] = {}): seq[TableRow] =
  ## The jobs that are free, and those that may soon be.
  for id, club in game.clubs:
    if not game.isInNews(id): continue
    var value = freeJob
    if club.manager.isSome:
      let job = game.judge(id, kept)
      if job.security >= comfortable: continue
      value = job.demands - job.security
    result.add TableRow(manager: club.manager, club: some(id), value: value)
  result.sortByValue

func isHuman*(game: Game; row: TableRow; kind: ManagerTableKind): bool =
  ## Is it about one of the people who play? One on holiday has no job to lose.
  case kind
  of byReputation, byPoints: game.managers[row.manager.get].human.isSome
  of byDanger: game.isLedByHuman(row.club.get)

func rankBest*(best, others: seq[BestManager]): seq[BestManager] =
  ## The hall of fame, with those others who have earned a place in it. It is full from the
  ## beginning, unless the file with those who came with the game was missing.
  result = best
  for manager in others:
    let isFull = result.len >= famousPlaces
    if manager.points <= (if isFull: result[^1].points else: 0): continue
    if isFull: result[^1] = manager else: result.add manager
    result.sortBySwapping(func (one, other: BestManager): bool = one.points > other.points)
