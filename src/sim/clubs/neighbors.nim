## Where clubs are: how far apart, who shares a ground, and who is a neighbour of whom.

import std/[math, options]
import ../[clubs, games, teams]

# --- Distances ---
# How far apart clubs are.

const mapScale = (975.0, 0.01) ## in this order, for the original's rounding

func wrapByte*(number: int): int = floorMod(number + 128, 256) - 128
  ## The original keeps some numbers in 8 bits, and others come out if they do not fit.

func wrapShort*(number: int): int = floorMod(number + 0x8000, 0x10000) - 0x8000
  ## The same for 16 bits: whoever would have the most gets less than nothing.

func findDistance*(one, other: Club): Option[int] =
  ## The distance between two clubs, if the map has both.
  if one.x == 0 or other.x == 0: return none(int)
  let (across, along) = (one.x - other.x, one.y - other.y)
  let (scale, unit) = mapScale
  some(int(sqrt(float(across * across + along * along)) * scale * unit))

# --- Home grounds ---
# Whose ground is whose, and which clubs are neighbours.

func isNeighbour*(game: Game; one, other: ClubId): bool =
  ## Are both teams from the same town?
  game.countryOf(one) == game.countryOf(other) and game.clubs[one].town == game.clubs[other].town

func sharesGround*(game: Game; one, other: ClubId): bool =
  ## Do both teams play in the same place?
  game.isNeighbour(one, other) and game.clubs[one].ground == game.clubs[other].ground

func isAtHome*(game: Game; team, ground: ClubId): bool =
  ## Is it the team's own ground, or one that it shares? A national team is at home in its country.
  template club: untyped = game.clubs[team]
  if team == ground or game.sharesGround(team, ground): true
  elif club.isNational:
    some(team) == game.countryOf(ground) or
      club.isUnder21 and club.nation == game.clubs[ground].nation
  else: false
