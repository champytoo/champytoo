## A competition's tables in parts that fit on a page: those of all divisions that are linked, from
## the highest down, and of all groups.

import std/options
import ../games
import tables

type TablePart* = object
  competition*: CompetitionId
  group*: int
  first*, count*: int ## lines, from 0
  isWhole*: bool ## the table has no other part

const mostLines* = 12 ## of a part

func isSameTable*(one, other: TablePart): bool =
  (one.competition, one.group) == (other.competition, other.group)

func listLinked(game: Game; id: CompetitionId): seq[CompetitionId] =
  ## The division, or other competition, with all above and below it that have tables.
  var current = id
  while game.competitions[current].divisionAbove.isSome:
    current = game.competitions[current].divisionAbove.get
  result = @[]
  while true:
    if game.competitions[current].groups > 0: result.add current
    let below = game.competitions[current].divisionBelow
    if int(below) == 0: return
    current = below

func splitTable(competition: CompetitionId; group, count: int): seq[TablePart] =
  ## A long table has two parts, which can have lines in common.
  if count <= mostLines:
    return @[TablePart(competition: competition, group: group, count: count, isWhole: true)]
  result = @[]
  for first in [0, count - mostLines]:
    result.add TablePart(competition: competition, group: group, first: first, count: mostLines)

func listTableParts*(game: Game; id: CompetitionId;
                     countLines: proc (id: CompetitionId; group: int): int {.noSideEffect.}):
    seq[TablePart] =
  result = @[]
  for competition in game.listLinked(id):
    for group in 0 ..< game.competitions[competition].groups:
      result.add competition.splitTable(group, countLines(competition, group))

func startOf(parts: seq[TablePart]; number: int): int =
  ## The first part of the same table.
  result = number
  while result > 0 and parts[result - 1].isSameTable(parts[number]): dec result

func previousTable*(parts: seq[TablePart]; shown: int): Option[int] =
  ## Where the table before the one shown begins, if there is any.
  let start = parts.startOf(shown)
  if start > 0: some(parts.startOf(start - 1)) else: none(int)

func nextTable*(parts: seq[TablePart]; shown: int): Option[int] =
  for number in shown + 1 .. parts.high:
    if not parts[number].isSameTable(parts[shown]): return some(number)
  none(int)

func otherPart*(parts: seq[TablePart]; shown: int): Option[int] =
  ## The other part of the same table.
  for number in [shown - 1, shown + 1]:
    if number in 0 .. parts.high and parts[number].isSameTable(parts[shown]): return some(number)
  none(int)

func hasZoneFrom*(table: LeagueTable; line: int): bool =
  ## Does it mean something else to be on this line than on the one above it? If nobody goes up, the
  ## first is still the champion.
  let bottom = table.lines.len - table.goDown
  line > 0 and line in [max(table.goUp, 1), table.goUp + table.playToGoUp,
                        bottom - table.playToStay, bottom]
