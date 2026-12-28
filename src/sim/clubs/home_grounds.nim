## Whose ground is whose, and which clubs are neighbours.

import std/options
import ../[games, teams]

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
