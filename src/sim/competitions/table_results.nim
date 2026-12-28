## How a result changes a table, and what the books of a club say about its league.

import ../lists
import ../clubs/season_books
import ../matches/matches
import tables

func pointsFor*(goals: array[MatchSide, int]; side: MatchSide; perWin: int): int =
  if goals[side] > goals[side.other]: perWin
  elif goals[side] == goals[side.other]: 1
  else: 0

func note(balance: var Balance; scored, conceded: int) =
  if scored > conceded: inc balance.won
  elif scored == conceded: inc balance.drawn
  else: inc balance.lost
  balance.scored += scored
  balance.conceded += conceded

func noteResult*(table: var LeagueTable; club: ClubId; goals: array[MatchSide, int];
                 side: MatchSide) =
  ## Count a match for one of its teams.
  for line in table.lines.mitems:
    if line.club != club: continue
    inc line.played
    line.points += goals.pointsFor(side, table.pointsPerWin)
    let (scored, conceded) = (goals[side], goals[side.other])
    case side
    of homeSide: line.home.note(scored, conceded)
    of awaySide: line.away.note(scored, conceded)
    table.news = newResults
    return
  raise newException(ValueError, "a team is not in the table that it plays for")

func noteTable*(finish: var LeagueFinish; line: Standing) =
  ## Write down how a club stands now.
  let total = line.total
  (finish.played, finish.won, finish.drawn, finish.lost) =
    (line.played, total.won, total.drawn, total.lost)
  (finish.goalsFor, finish.goalsAgainst, finish.points) =
    (total.scored, total.conceded, line.points)
