## The tables of leagues and of the groups in cups.

import std/options
import lists

type
  Fate* = enum
    ## What is certain about a team before the last match.
    undecidedYet, champion, goesUp, inPlayoffs, goesDown, cannotGoUp
  Standing* = object
    ## A line of a table.
    club*: ClubId
    fate*: Fate
    played*, points*: int
  LeagueTable* = object
    lines*: seq[Standing]
    matches*: int ## that each team plays
    pointsPerWin*: int
    # How many of the best and of the worst go up, down, or into playoffs about that.
    goUp*, playToGoUp*, playToStay*, goDown*: int

func findLine*(table: LeagueTable; club: ClubId): Option[Standing] =
  for line in table.lines:
    if line.club == club: return some(line)
