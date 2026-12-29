## How competitions stand: what results do to the tables, what is already certain, and who is best.

import std/options
import ../[games, lists]
import ../clubs/club_records
import ../matches/matches
import competition_ranks, cup_draws, famous_competitions, fixtures, league_plans, tables

# --- Table results ---
# How a result changes a table, and what the books of a club say about its league.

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

# --- Mutual points ---
# Teams with the same points, told apart by the matches between them.

const (winPoints, drawPoints) = (2, 1)

func findTied(table: LeagueTable; border: int): Slice[int] =
  ## All lines with as many points as those on each side of a border in the table.
  result = border - 1 .. border
  while result.a > 0 and table.hasSamePoints(result.a - 1, border - 1): dec result.a
  while result.b < table.lines.high and table.hasSamePoints(result.b + 1, border): inc result.b

func compareTied*(table: var LeagueTable; border: int; matches: seq[Fixture]): Slice[int] =
  ## Order those with the same points at a border by the points from their own matches, and return
  ## which lines they have.
  result = table.findTied(border)
  for match in matches:
    var lines: array[MatchSide, int] = [-1, -1]
    for line in result:
      for side in MatchSide:
        if table.lines[line].club == match.teams[side]: lines[side] = line
    if lines[homeSide] < 0 or lines[awaySide] < 0: continue
    let (home, away) = (match.goals[homeSide], match.goals[awaySide])
    if home == away:
      for side in MatchSide: table.lines[lines[side]].mutualPoints += drawPoints
    else:
      let winner = if home > away: homeSide else: awaySide
      table.lines[lines[winner]].mutualPoints += winPoints
  table.lines.toOpenArray(result.a, result.b).sortBySwapping(proc (one, other: Standing): bool =
    one.mutualPoints > other.mutualPoints)

# --- Table parts ---
# A competition's tables in parts that fit on a page: those of all divisions that are linked, from
# the highest down, and of all groups.

type TablePart* = object
  competition*: CompetitionId
  group*: int
  first*, count*: int ## lines, from 0
  isWhole*: bool ## the table has no other part

const mostLines* = 12 ## of a part

func isSameTable(one, other: TablePart): bool =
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

# --- League verdicts ---
# What the table of a league makes certain, however the matches that are left end.

type
  VerdictKind* = enum
    winsTitle, winsPromotion, reachesPlayoffs, cannotGoUp, hasToPlayToStay, goesDownNow
  Verdict* = object
    kind*: VerdictKind
    line*: int ## of the table, from 0
  Zones = object
    ## The parts of a table, by the lines that they begin with.
    playoffs, middle, danger, relegation, ending: int

func zones(table: LeagueTable): Zones =
  let count = table.lines.len
  Zones(playoffs: table.goUp, middle: table.goUp + table.playToGoUp,
        danger: count - table.goDown - table.playToStay, relegation: count - table.goDown,
        ending: count)

func judgeTop(table: LeagueTable; zones: Zones; plan: LeaguePlan): seq[Verdict] =
  ## Who is certain to go up or to play for it.
  func listSafe(kind: VerdictKind; first: int): seq[Verdict] =
    ## The teams above a line that nobody from there on can catch.
    result = @[]
    for line in 0 ..< first:
      if not table.canBeCaught(line, first ..< zones.ending):
        result.add Verdict(kind: kind, line: line)
  let promoted = if promotions in plan.leftForLater: @[]
                 else: listSafe(winsPromotion, zones.playoffs)
  let players = if table.playToGoUp > 0: listSafe(reachesPlayoffs, zones.middle) else: @[]
  if lostHopes in plan.leftForLater: players & promoted else: promoted & players

func judgeBottom*(table: LeagueTable; kind: VerdictKind; first: int): seq[Verdict] =
  ## Who is below a line and cannot come above it any more.
  result = @[]
  for line in first ..< table.lines.len:
    if not table.canCatch(line, 0 ..< first): result.add Verdict(kind: kind, line: line)

func judge*(table: LeagueTable; plan: LeaguePlan; leaderIsReserveTeam = false): seq[Verdict] =
  ## All that is certain now, in the order to tell it. Reserve teams cannot win a league.
  let zones = table.zones
  let isShared = plan.titleRule == byPlayoff and table.hasSamePoints(0, 1)
  if not table.canBeCaught(0, 1 ..< zones.ending) and not isShared and not leaderIsReserveTeam:
    result.add Verdict(kind: winsTitle, line: 0)
  result.add table.judgeTop(zones, plan)
  if table.goUp > 0 and lostHopes notin plan.leftForLater:
    result.add table.judgeBottom(cannotGoUp, zones.middle)
  if table.playToStay > 0: result.add table.judgeBottom(hasToPlayToStay, zones.danger)
  if relegations notin plan.leftForLater:
    for verdict in table.judgeBottom(goesDownNow, zones.relegation):
      if plan.division != italianFirst or
          not table.hasSamePoints(verdict.line, zones.relegation - 1): result.add verdict

# --- Club tables ---
# The clubs of a competition in order of their form or of their crowds.

type
  ClubTableKind* = enum
    byForm, byCrowds
  ClubTableRow* = object
    club*: ClubId
    value*: int ## what puts it before others
  Competitor* = object
    ## A club in the competition.
    club*: ClubId
    crowds*: Crowds ## of this season

func valueOf(game: Game; kind: ClubTableKind; competitor: Competitor): int =
  ## 0 if there is nothing to go by yet.
  case kind
  of byForm:
    template club: untyped = game.clubs[competitor.club]
    if club.homeForm[0] >= 0: club.recentForm else: 0
  of byCrowds:
    if competitor.crowds.matches == 0: 0 else: competitor.crowds.sum div competitor.crowds.matches

func rankClubs*(game: Game; kind: ClubTableKind; competitors: seq[Competitor]): seq[ClubTableRow] =
  ## The best first. Those about whom nothing is known are left out.
  for competitor in competitors:
    let value = game.valueOf(kind, competitor)
    if value != 0: result.add ClubTableRow(club: competitor.club, value: value)
  result.sortBySwapping(func (one, other: ClubTableRow): bool = one.value > other.value)

# --- Best players ---
# Who is best in a competition, by what they did there this season.

type
  PlayerTable* = enum
    ## What the players are compared by.
    byRating, byGoals, byAssists, byAwards, byDiscipline
  PlayerSeason* = tuple[player: PlayerId; record: PlayingRecord]
  RankedPlayer* = tuple[player: PlayerId; value: int]

const
  fewGames = 3 ## say nothing about how good somebody is
  yellowPoints = 5 ## for the discipline where nobody else counts points
  redPoints = 10

func tooFewGames*(kind: CompetitionKind; leaderGames: int): int =
  ## So many games are too few for an average rating. In a league it depends on how often the leader
  ## of the table has played.
  if kind == league: max(fewGames, leaderGames div 3) else: fewGames

func countDiscipline(record: PlayingRecord): int =
  ## The points for the cards of a player.
  record.yellowCards * yellowPoints + record.redCards * redPoints

func listOutsideLeagues*(game: Game; kind: CompetitionKind): seq[PlayerSeason] =
  ## What everybody has done for his club in Europe or for his country. Nobody counts the points of
  ## players for these matches. What they do in the cups of a country nobody writes down at all.
  result = @[]
  func total(record: PlayingRecord): PlayingRecord =
    result = record
    result.discipline = record.countDiscipline
  case kind
  of european:
    for id, player in game.players: result.add (id, player.europeanSeason.total)
  of international:
    for id, player in game.players: result.add (id, player.nationalSeason.total)
  of league, domesticCup: discard

func value(record: PlayingRecord; table: PlayerTable; tooFew: int): int =
  ## What a player gets into the table with; 0 for nothing. An average is in hundredths.
  case table
  of byRating: (if record.games > tooFew: record.ratingSum * 100 div record.games else: 0)
  of byGoals: record.goals
  of byAssists: record.assists
  of byAwards: record.bestMan
  of byDiscipline: record.discipline

func rank*(seasons: openArray[PlayerSeason]; table: PlayerTable;
           tooFew: int): seq[RankedPlayer] =
  ## All who have something to show, the best first; or the worst, for the discipline.
  for season in seasons:
    let value = season.record.value(table, tooFew)
    if value != 0: result.add (season.player, value)
  result.sortBySwapping(proc (one, other: RankedPlayer): bool = one.value > other.value)

# --- Entered competitions ---
# The competitions that a team is in, for those who want to see where it stands.

type
  Link* = enum
    ## What binds a team to a competition, the most important first.
    hasTable, hasMatchAhead, isInRound, hadMatch, isEntered
  Links* = set[Link]

func hasInRound*(draw: openArray[Tie]; competition: Competition; club: ClubId): bool =
  ## Is a team in the current round of a cup? `draw` has a line for each team that is left. In
  ## groups each of them is in its own, otherwise the first half has the pairs.
  let number = competition.currentRound
  let round = if number in 0 .. competition.rounds.high: competition.rounds[number]
              else: CompetitionRound(stage: friendlyMatch)
  let count = if round.isInGroups and competition.groups > 0: draw.len else: draw.len div 2
  for tie in draw[0 ..< count]:
    if some(club) in [tie.home.team, tie.home.other, tie.away.team, tie.away.other]: return true
  false

func listEntered*(game: Game; links: List[CompetitionId, Links]; withTable: bool):
                  seq[CompetitionId] =
  ## The competitions that a team is in, or only those where it is in a table. Its league comes
  ## first, then where it still plays, and last where it is out.
  result = @[]
  for link in Link:
    for id in links.ids:
      let isLeague = game.competitions[id].kind == league
      if link in links[id] and (link != hasTable or isLeague) and id notin result and
          (hasTable in links[id] or not withTable) and game.isMajor(id):
        result.add id
