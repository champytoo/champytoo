## Which number each team of a division gets in the schedule.

import std/[options, sequtils]
import ../games
import ../clubs/home_grounds

func keepNeighborsApart*(game: Game; teams: seq[ClubId]): seq[ClubId] =
  ## The teams in an order in which those from the same place are half of the table away from each
  ## other. In the schedule, one of two such teams is always away when the other is at home.
  let half = (teams.len + 1) div 2
  var places = newSeq[Option[ClubId]](teams.len)
  var pairs = 0
  func hasPlace(team: ClubId): bool = some(team) in places
  for i, team in teams:
    for other in teams[i + 1 .. ^1]:
      if pairs < half and not team.hasPlace and not other.hasPlace and
          game.isNeighbour(team, other):
        places[pairs] = some(team)
        places[half + pairs] = some(other)
        inc pairs
  for team in teams:
    if not team.hasPlace: places[places.find(none(ClubId))] = some(team)
  places.mapIt(it.get)
