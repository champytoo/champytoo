## What the place of a club in its league means to its board.

import ../clubs
import ../competitions/tables

const
  (worthOfLast, worthOfBest) = (5000, 8000) ## of a place in the table
  lossPerPercent = 55 ## of the way down the table
  expectationWeight = 4000
  matchesInFive = 5 ## the board is silent before one in so many was played
  matchesBetween = 10

func judgePosition*(table: LeagueTable; place, expected: int): int =
  ## How content a board is with a place in the table, counted from 1, up to 10000. More is allowed
  ## to a club from which not much was expected.
  let teams = table.lines.len
  let percent = clamp(place * 100 div max(1, teams), 1, 100)
  let worth = max(worthOfLast, worthOfBest - lossPerPercent * percent)
  let tolerance = min(teams, teams * 100 div max(1, 300 - 25 * expected))
  clamp(worth + (expected - place) * expectationWeight div tolerance, 1, mostConfidence)

func rememberVerdict*(club: var Club; verdict: int; table: LeagueTable; played: int) =
  ## Move the board's opinion of the season towards a verdict, the more of it was played.
  let half = table.matches div 2
  let counted = min(played, half)
  club.pastConfidence = (verdict * counted + club.pastConfidence * (half - counted)) div half

func isTimeToComment*(club: Club; table: LeagueTable; played: int): bool =
  ## Does the board say what it thinks? It does so after every tenth match.
  played >= table.matches div matchesInFive and
    played mod matchesBetween == club.personality mod matchesBetween
