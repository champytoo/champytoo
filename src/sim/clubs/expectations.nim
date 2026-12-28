## What place each team should reach in a competition, by how good and rich it is.

import std/options
import ../[games, swap_sorting]

type Expectation* = object
  team*: ClubId
  place*: int ## from 1

func expectInLeague(game: Game; team: ClubId; rank, teams: int): int =
  ## The rank, but nobody is thought to be far down. The last season counts as much as that.
  let place = rank * 5 div 6
  template club: untyped = game.clubs[team]
  let before = if club.division == club.lastDivision: club.lastPosition else: teams div 2
  (place + before) div 2

func expectPlaces*(game: Game; competition: CompetitionId; teams: seq[ClubId];
                   standings: seq[int]): seq[Expectation] =
  ## `standings` has a number for each of the teams.
  type Candidate = tuple[team: ClubId; standing: int]
  var candidates: seq[Candidate]
  for i, team in teams: candidates.add (team, standings[i])
  candidates.sortBySwapping(proc (one, other: Candidate): bool = one.standing > other.standing)
  result = @[]
  for i, candidate in candidates:
    let rank = i + 1
    let place = if game.competitions[competition].kind == league:
                  game.expectInLeague(candidate.team, rank, teams.len)
                else: rank
    result.add Expectation(team: candidate.team, place: place)
