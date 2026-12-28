## Who plays whom in which round, if every team is to meet all others.
##
## Teams are only numbers here, from 1 on. All but the last one go around in a circle; the last one
## meets each in turn. If the number of teams is odd, there is no last one, and its opponent rests.

import ../matches/matches

type
  Meeting = object
    opponent: int
    isAtHome: bool
  Turn* = object
    ## How far somebody is in going through all matches: first all rounds, then all of them again
    ## with the other teams at home.
    isReturn*: bool
    round*, team*: int

func countPlaces*(teams: int): int = teams + teams mod 2
  ## The teams with the one that is not there if their number is odd.

func findMeeting(team, round, places: int): Meeting =
  ## Whom a team meets in a round.
  let others = places - 1
  if team == places:
    for other in 1 .. others:
      if findMeeting(other, round, places).opponent == places:
        return Meeting(opponent: other, isAtHome: other > places div 2)
  var other = (round - team + 2 * others + 1) mod others + 1
  if other == team: Meeting(opponent: places, isAtHome: team <= places div 2)
  else: Meeting(opponent: other, isAtHome: (team + other) mod 2 == (if team < other: 1 else: 0))

func findNextMatch*(turn: var Turn; teams: int): array[MatchSide, int] =
  ## Go on to the next match. The teams in it are counted from 0.
  let places = teams.countPlaces
  result = [0, 0]
  while true:
    inc turn.team
    if turn.team > places:
      turn.team = 1
      inc turn.round
      if turn.round > places - 1:
        turn.round = 1
        turn.isReturn = not turn.isReturn
    if turn.round == 0 or turn.team > teams: continue
    let meeting = findMeeting(turn.team, turn.round, places)
    if meeting.isAtHome and meeting.opponent <= teams:
      result = [turn.team - 1, meeting.opponent - 1]
      if turn.isReturn: swap(result[homeSide], result[awaySide])
      return

func listMatches*(teams, meetings: int): seq[array[MatchSide, int]] =
  ## All matches in the order of the rounds, if the teams meet so often.
  var turn: Turn
  result = @[]
  for _ in 1 .. meetings * teams * (teams - 1) div 2: result.add turn.findNextMatch(teams)
