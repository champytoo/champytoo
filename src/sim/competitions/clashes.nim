## What stands in the way of a match on a day: other matches of the same teams, or in the same town.

import std/options
import ../games
import ../clubs/home_grounds
import competition_ranks, fixtures

type
  Proposal* = object
    ## A match for which a day is wanted.
    competition*: CompetitionId
    round*: int
    teams*: array[MatchSide, ClubId]
  Patience* = enum
    ## What is asked of a day. If no day is that good, less has to do.
    wantsRest ## none of the teams plays the day before or after, and the town has no other match
    wantsFreeTeams ## none of the teams plays on that day
    takesAnything
  Clash* = enum
    noClash, sameTeams, sameTown

const drawingStanding = 100 ## a club as good as that draws crowds

func attractsCrowds(game: Game; club: ClubId): bool =
  not game.clubs[club].isReserveTeam and game.clubs[club].standing >= drawingStanding

func fillsTown(game: Game; proposal: Proposal; other: Fixture): bool =
  ## Would two large crowds be in the same town?
  let (home, otherHome) = (proposal.teams[homeSide], other.teams[homeSide])
  game.isNeighbour(otherHome, home) and game.isAtHome(otherHome, other.ground) and
    game.attractsCrowds(home) and game.attractsCrowds(otherHome) and
    0 in [game.findTier(home), game.findTier(otherHome)]

func isAwayWithCountry(game: Game; proposal: Proposal; other: Fixture): bool =
  ## Would the countries play for the World Cup while clubs of theirs play in a good division?
  if proposal.competition != game.famous[worldCupPlayoffs] or
      game.clubs[other.teams[homeSide]].isUnder21: return false
  var isLowMatch = true
  for team in other.teams:
    if game.findTier(team) == 0: isLowMatch = false
  if isLowMatch: return false
  for team in other.teams:
    if game.clubs[team].nation.isSome and game.clubs[team].nation.get in proposal.teams: return true
  false

func findClash*(game: Game; proposal: Proposal; other: Fixture; daysApart: int;
                patience: Patience): Clash =
  ## Why a match cannot be, because of another one so many days away.
  let isTooNear = case patience
    of wantsRest: true
    of wantsFreeTeams: daysApart == 0
    of takesAnything: false
  if isTooNear:
    for team in other.teams:
      if team in proposal.teams: return sameTeams
  if daysApart == 0 and patience == wantsRest and
      game.round(proposal.competition, proposal.round).groundRule == onOwnGround and
      (game.sharesGround(other.ground, proposal.teams[homeSide]) or
       game.fillsTown(proposal, other)): return sameTown
  if game.isAwayWithCountry(proposal, other): return sameTeams
  noClash

func outranks*(game: Game; one, other: CompetitionId): bool =
  ## Does a match of one competition push away one of the other?
  game.competitions[one].kind > game.competitions[other].kind or
    one notin game.friendlies and other in game.friendlies
