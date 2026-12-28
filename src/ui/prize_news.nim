## Telling a team about money that it has won.

import std/strutils
import ../sim/games
import ../sim/competitions/prizes
import display, money, round_names, wording

const
  title = "Prize Money"
  awarded = "$1 have been awarded $2 for $3."

func describePoints(points: int): string =
  if points > 1: spell(points) & " points" else: "point"

func describeReason(game: Game; prize: Prize): string =
  let id = prize.competition
  case prize.reason
  of reachedRound: "reaching the " & game.nameRound(id, prize.round, fullStageForm)
  of wonPoints:
    "the $1 gained in today's $2 match" % [describePoints(prize.points),
                                           game.nameRound(id, prize.matchRound, fullForm)]
  of finishedAt: "finishing $1 in the $2" % [ordinal(prize.place), game.competitions[id].name]
  of sharedTitle: "sharing the " & game.competitions[id].name
  of wonTitle: "winning the " & game.competitions[id].name

func tellPrize*(game: Game; team: ClubId; prize: Prize): Message =
  ## What was won, and with what.
  Message(team: team, title: title, text: awarded % [
    game.clubs[team].englishLongName, describeMoney(prize.amount), game.describeReason(prize)])
