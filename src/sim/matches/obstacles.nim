## What keeps a player of a team from today's match.

import ../teams
import ../players/bans
import ../teams/[availability, squads]
import contests, season_counts

type Obstacle* = enum
  isLentOut, isInjured, lacksPermit
  servesCountry ## he is with his national team
  staysWithClub ## his national team plays today without him
  isCupTied
  movedTooLate ## to play in this competition
  isSuspended
  isRefused ## by the club that he is borrowed from, as it is the opponent

proc findObstacleHere*(contest: Contest; side: MatchSide; id: PlayerId): Option[Obstacle] =
  ## The first thing that keeps a player from the match, if he is with the team at all.
  template player: untyped = contest.game.players[id]
  template competition: untyped = contest.game.competitions[contest.match.competition.get]
  let team = contest.team(side).club.get
  if player.daysInjured != 0: return some(isInjured)
  if not player.hasWorkPermit: return some(lacksPermit)
  let isAway = contest.stage.isWithCountry(contest, id)
  if isAway and some(team) != player.nation and not contest.clubOf(side).isUnder21:
    return some(servesCountry)
  if contest.game.isNational(team) and not isAway and not player.isMadeUp:
    return some(staysWithClub)
  let bar = contest.stage.findCupBar(contest, side, id)
  if bar.isSome: some(if bar.get == justMoved: movedTooLate else: isCupTied)
  elif not contest.isFriendly and
      player.bans[competition.banKind].state(contest.game.today.get) == bannedNow:
    some(isSuspended)
  elif contest.game.isBorrowed(team, player) and player.club == contest.team(side.other).club:
    some(isRefused)
  else: none(Obstacle)

proc findObstacle*(contest: Contest; side: MatchSide; id: PlayerId): Option[Obstacle] =
  ## The first thing that keeps a player of the squad from the match.
  let team = contest.team(side).club.get
  if contest.game.isLentOut(team, contest.game.players[id]): some(isLentOut)
  else: contest.findObstacleHere(side, id)
