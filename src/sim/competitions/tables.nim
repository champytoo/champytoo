## The tables of leagues and of the groups in cups.

import std/options
import ../[lists, swap_sorting]

const mostTableMatches* = 49 ## that a table has room for

type
  Fate* = enum
    ## What is certain about a team before the last match.
    undecidedYet, champion, goesUp, inPlayoffs, goesDown, cannotGoUp
  Balance* = object
    ## How the matches of a team ended, those at home or the others.
    won*, drawn*, lost*, scored*, conceded*: int
  Standing* = object
    ## A line of a table.
    club*: ClubId
    fate*: Fate
    played*, points*: int
    home*, away*: Balance
    mutualPoints*: int ## from the matches between teams that only these can tell apart
    positions*: array[mostTableMatches + 1, int] ## where it was after so many matches
  TableNews* = enum
    ## Whether something has happened that the rules still have to look at.
    nothingNew, newResults, newOrder
  LeagueTable* = object
    lines*: seq[Standing]
    matches*: int ## that each team plays
    pointsPerWin*: int
    # How many of the best and of the worst go up, down, or into playoffs about that.
    goUp*, playToGoUp*, playToStay*, goDown*: int
    news*: TableNews

func `+`*(one, other: Balance): Balance =
  Balance(won: one.won + other.won, drawn: one.drawn + other.drawn, lost: one.lost + other.lost,
        scored: one.scored + other.scored, conceded: one.conceded + other.conceded)

func total*(line: Standing): Balance = line.home + line.away
  ## All matches of a team together.

func hasBegun*(table: LeagueTable): bool = table.lines.len > 0 and table.lines[0].played > 0
  ## Has the best team played?

func findLine*(table: LeagueTable; club: ClubId): Option[Standing] =
  for line in table.lines:
    if line.club == club: return some(line)
  none(Standing)

func isBetter*(one, other: Standing; countsDifference: bool): bool =
  ## Has a team done better? Some competitions compare the goals that were scored before those that
  ## were conceded, others the difference first.
  let (mine, theirs) = (one.total, other.total)
  func rank(balance: Balance): (int, int) =
    if countsDifference: (balance.scored - balance.conceded, balance.scored)
    else: (balance.scored, -balance.conceded)
  (one.points, mine.rank) > (other.points, theirs.rank)

func order*(table: var LeagueTable; countsDifference: bool) =
  ## Put the best first.
  table.lines.sortBySwapping(proc (one, other: Standing): bool =
    one.isBetter(other, countsDifference))

func orderByName*(table: var LeagueTable;
                  nameOf: proc (club: ClubId): string {.noSideEffect.}) =
  ## Put the clubs in the order of the alphabet.
  table.lines.sortBySwapping(proc (one, other: Standing): bool =
    nameOf(one.club) < nameOf(other.club))

func isOver*(table: LeagueTable): bool =
  ## Has every team played all its matches?
  for line in table.lines:
    if line.played < table.matches: return false
  true

func canReach(table: LeagueTable; behind, ahead: int): bool =
  ## Can one team still come past another? If both have played all their matches it cannot.
  let (hunter, hunted) = (table.lines[behind], table.lines[ahead])
  let mostPoints = hunter.points + table.pointsPerWin * (table.matches - hunter.played)
  mostPoints >= hunted.points and
    (hunter.played != table.matches or hunted.played != table.matches)

func canBeCaught*(table: LeagueTable; place: int; others: Slice[int]): bool =
  ## Can a team still be overtaken by one of these? Places count from 0.
  for other in others:
    if table.canReach(other, place): return true
  false

func canCatch*(table: LeagueTable; place: int; others: Slice[int]): bool =
  ## Can a team still come past one of these?
  for other in others:
    if table.canReach(place, other): return true
  false

func hasSamePoints*(table: LeagueTable; place, other: int): bool =
  table.lines[place].points == table.lines[other].points
