## What is said after a match: about a trophy, a surprise, and to the manager.

import std/strutils
import ../sim/games
import ../sim/matches/[match_verdicts, matches]
import display, round_names, table_news

const
  shockText = "$1 have suffered a shock $2$3defeat at the hands of $4 in the $5."
  voteText = "$1 win the vote to host the $2 $3 tournament."

func nameStage*(game: Game; match: Match): string =
  game.nameRound(match.competition.get, match.round, fullStageForm)

func score(match: Match; first, second: MatchSide): string =
  $match.teams[first].goals & "-" & $match.teams[second].goals

func tellTrophy*(game: Game; cup: CompetitionId; winner: ClubId): Message =
  ## To everybody.
  let text = "$1 win the $2" % [game.clubs[winner].englishLongName, game.competitions[cup].name]
  Message(competition: some(cup), title: game.titleOfSeason, text: text, isLine: true)

func tellHost*(game: Game; cup: CompetitionId; year: int): Message =
  ## Where the tournament is held in that year.
  let host = game.clubs[game.competitions[cup].host.get].englishLongName
  Message(competition: some(cup), title: $year & " Host Nation",
          text: voteText % [host, $year, game.competitions[cup].name])

func describeResult*(game: Game; match: Match; side: MatchSide): string =
  ## Such as `3-1 FA Challenge Cup Third Round win against Everton`, with the most goals first.
  let (goals, others) = (match.teams[side].goals, match.teams[side.other].goals)
  let outcome = if goals > others: "win" elif goals == others: "draw" else: "defeat"
  let first = if goals > others: side else: side.other
  "$1 $2 $3 against $4" % [match.score(first, first.other), game.nameStage(match), outcome,
                           game.clubs[match.teams[side.other].club.get].englishLongName]

func tellShock*(game: Game; match: Match; side: MatchSide; shock: Shock): Message =
  ## A surprise that everybody hears of. It is the story of the winner if that is a small club.
  let (loser, winner) = (match.teams[side].club.get, match.teams[side.other].club.get)
  let goals = if match.teams[side].goals == match.teams[side.other].goals: "penalty shootout "
              else: match.score(side.other, side) & " "
  let text = shockText % [game.clubs[loser].englishLongName, goals,
                          (if game.isHomeDefeat(match, side): "home " else: ""),
                          game.clubs[winner].englishLongName, game.nameStage(match)]
  if shock == giantKilling: Message(team: winner, title: "Giant Killing Feat", text: text)
  else: Message(team: loser, title: "Shock Defeat", text: text)
