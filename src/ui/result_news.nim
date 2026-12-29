## What is said after a match: about a trophy, a surprise, and to the manager.

import ../sim/games
import ../sim/matches/[match_verdicts, matches]
import display, languages, round_names, table_news

func nameStage*(game: Game; match: Match): string =
  game.nameRound(match.competition.get, match.round, fullStageForm)

func score(match: Match; first, second: MatchSide): string =
  $match.teams[first].goals & "-" & $match.teams[second].goals

func tellTrophy*(game: Game; cup: CompetitionId; winner: ClubId): Message =
  ## To everybody.
  let text = tr("{team} win the {competition}", team = game.clubs[winner].englishLongName,
                competition = game.competitions[cup].name)
  Message(competition: some(cup), title: game.titleOfSeason, text: text, isLine: true)

func tellHost*(game: Game; cup: CompetitionId; year: int): Message =
  ## Where the tournament is held in that year.
  let host = game.clubs[game.competitions[cup].host.get].englishLongName
  Message(competition: some(cup), title: tr("{year} Host Nation", year = year),
          text: tr("{host} win the vote to host the {year} {competition} tournament.", host = host,
                   year = year, competition = game.competitions[cup].name))

func describeResult*(game: Game; match: Match; side: MatchSide): string =
  ## Such as `3-1 FA Challenge Cup Third Round win against Everton`, with the most goals first.
  let (goals, others) = (match.teams[side].goals, match.teams[side.other].goals)
  let first = if goals > others: side else: side.other
  let (score, round) = (match.score(first, first.other), game.nameStage(match))
  let opponent = game.clubs[match.teams[side.other].club.get].englishLongName
  if goals > others: tr("{score} {round} win against {opponent}", score = score, round = round,
                        opponent = opponent)
  elif goals == others: tr("{score} {round} draw against {opponent}", score = score, round = round,
                           opponent = opponent)
  else: tr("{score} {round} defeat against {opponent}", score = score, round = round,
           opponent = opponent)

func describeShock(game: Game; match: Match; side: MatchSide): string =
  let loser = game.clubs[match.teams[side].club.get].englishLongName
  let winner = game.clubs[match.teams[side.other].club.get].englishLongName
  let (round, score) = (game.nameStage(match), match.score(side.other, side))
  if match.teams[side].goals == match.teams[side.other].goals:
    tr("{loser} have suffered a shock penalty shootout defeat at the hands of {winner} in the " &
       "{round}.", loser = loser, winner = winner, round = round)
  elif game.isHomeDefeat(match, side):
    tr("{loser} have suffered a shock {score} home defeat at the hands of {winner} in the {round}.",
       loser = loser, score = score, winner = winner, round = round)
  else: tr("{loser} have suffered a shock {score} defeat at the hands of {winner} in the {round}.",
           loser = loser, score = score, winner = winner, round = round)

func tellShock*(game: Game; match: Match; side: MatchSide; shock: Shock): Message =
  ## A surprise that everybody hears of. It is the story of the winner if that is a small club.
  let (loser, winner) = (match.teams[side].club.get, match.teams[side.other].club.get)
  let text = game.describeShock(match, side)
  if shock == giantKilling: Message(team: winner, title: tr"Giant Killing Feat", text: text)
  else: Message(team: loser, title: tr"Shock Defeat", text: text)
