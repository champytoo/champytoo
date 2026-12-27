## The match that is played or shown.

import std/options
import clubs, lists

type
  MatchSide* = enum
    homeSide, awaySide
  AppearanceStatus* = enum
    onBench, replaced, carriedOff, sentOff, injured, playing, cameOn
  Appearance* = object
    ## What whoever wears one of the shirts did in the match so far.
    status*: AppearanceStatus
    minuteOn*, minuteOff*: int
    yellowCards*, redCard*: int
    rating*, goals*: int
    level*: int ## how well he plays now
  MatchTeam* = object
    ## One side of the match.
    club*: Option[ClubId]
    importance*: int ## of the match for the team, from 1 to 20
    colors*: Colors
    substitutions*: int
    replacedCount*: int ## how many went off for a substitute
    sentOffCount*: int
    appearances*: array[1 .. shirtCount, Appearance]
  Match* = object
    competition*: Option[CompetitionId]
    teams*: array[MatchSide, MatchTeam]
    bestShirt*: int ## the man of the match, and his team
    bestTeam*: Option[ClubId]
    minute*, half*: int

func isOnPitch*(appearance: Appearance): bool = appearance.status in {playing, cameOn}

func findSide*(match: Match; club: ClubId): Option[MatchSide] =
  ## The side of the match that a team is.
  for side, team in match.teams:
    if team.club == some(club): return some(side)
