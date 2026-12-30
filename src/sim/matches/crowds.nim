## How important a match is, how many people come to it, and what they pay.

import std/[algorithm, options]
import ../teams
import ../clubs/neighbors
import ../competitions/[competition_ranks, tables]
import contests

# --- Importance ---
# How important a match is for a team, from 1 to `mostImportance`. The fans come for it, and the
# players need nerves for it.

const
  tournaments = {worldCup, europeanChampionship} ## all matches are in one country
  near = 50 ## a match against a club less far away counts for more, as against a neighbor
  mostRespect = 50 ## what a much better opponent adds, in tenths

func expectPoints(table: LeagueTable; line: Standing): int =
  ## What a team will have in the end if it goes on like this.
  if line.played == 0: 0 else: table.matches * line.points div line.played

func findGoals(table: LeagueTable; fate: Fate): seq[int] =
  ## The places, counted from 0, that a team still wants to reach or to stay above.
  let count = table.lines.len
  result = @[]
  if fate != champion: result.add 0
  if table.goUp > 0 and fate notin {champion, goesUp}: result.add table.goUp - 1
  if table.playToGoUp > 0 and fate notin {champion, goesUp, inPlayoffs}:
    result.add table.goUp + table.playToGoUp - 1
  if table.playToStay > 0 and fate notin {inPlayoffs, goesDown}:
    result.add count - table.goDown - table.playToStay - 1
  if table.goDown > 0 and fate != goesDown: result.add count - table.goDown - 1

func findTension(table: LeagueTable; line: Standing): int =
  ## How much a team needs its points, in percent: all that it can still win for a place that it
  ## only just reaches. Early in the season it matters less.
  var expected: seq[int]
  for other in table.lines: expected.add table.expectPoints(other)
  expected.sort(Descending)
  let most = line.points + table.pointsPerWin * (table.matches - line.played)
  for goal in table.findGoals(line.fate):
    if expected[goal] in line.points + 1 .. most:
      result = max(result, 100 * (expected[goal] - line.points) div (most - line.points))
  let lateSeason = 3 * table.matches div 4
  result = result * min(line.played, lateSeason) div lateSeason

func findImportance*(contest: Contest; side: MatchSide; table: Option[LeagueTable]): int =
  ## The importance of the match for a team, which has a line in the table if there is one.
  template game: untyped = contest.game
  let id = contest.match.competition.get
  let (own, other) = (contest.team(side).club.get, contest.team(side.other).club.get)
  result = 10 * game.competitions[id].importance
  if table.isSome: result += table.get.findTension(table.get.findLine(own).get)
  else: result = result * game.weighStage(id) div 100
  let distance = game.clubs[own].findDistance(game.clubs[other])
  if game.isNeighbor(own, other): result *= 2
  elif distance.isSome and distance.get < near: result = result * (20 - distance.get div 5) div 10
  let respect = game.clubs[other].standing - game.clubs[own].standing
  result = clamp((result + clamp(respect, 0, mostRespect)) div 10, 1, mostImportance)

# --- Crowds ---
# How many fans of each side come, and what they pay.

const
  # How the ground is divided between the fans of both sides, if there are too many.
  leagueShares: array[MatchSide, int] = [7, 1]
  cupShares: array[MatchSide, int] = [3, 1]
  neutralShares: array[MatchSide, int] = [1, 1]

  leastUrgency = 5 ## how important every match is at least to the fans, of 20
  leastNationalUrgency = 8
  tierShares = [100, 60, 30, 20] ## percent of the fans who care for a league so far down
  portugueseShare = 75 ## percent of them who go to the matches in Portugal
  lukewarm = 50 ## the mood of fans who neither stay at home nor stream in
  leastCrowdAtFinal = 10_000 ## from each side
  neutralPrice = 25.0 ## of a ticket on a ground that belongs to neither
  pricePerStanding = 0.1 ## so much more costs a ticket for each point of a club's standing

func findUrgency(contest: Contest; side: MatchSide): int =
  ## How much the match matters to the fans.
  template club: untyped = contest.clubOf(side)
  max(contest.team(side).importance,
      if club.isNational and not club.isUnder21: leastNationalUrgency else: leastUrgency)

func countLoyal(contest: Contest; side: MatchSide): int =
  ## The fans who would come if all went well. Those of the away side mind the way.
  template club: untyped = contest.clubOf(side)
  let everybody = 1000 * club.following
  if side == homeSide: return everybody * contest.findUrgency(side) div 10
  if not contest.isAtHome(homeSide): return everybody
  let distance = contest.clubOf(homeSide).findDistance(club)
  if distance.isNone: club.following * (24 * contest.team(side).importance + 20)
  else: club.following * max(1000 - 8 * distance.get, 50) * contest.findUrgency(side) div 10

func findLeagueShare(contest: Contest; side: MatchSide): int =
  ## How many of 10000 fans go to a match of the league.
  let isPortuguese = contest.clubOf(homeSide).nation == contest.game.specialNations[thePortuguese]
  tierShares[contest.game.findTier(contest.team(side).club.get)] *
    (if isPortuguese: portugueseShare else: 100)

func findMood(club: Club): int =
  ## How gladly the fans come, in percent: it goes with how the board and they see the last matches.
  let mood = max(clamp(max(club.confidence, club.pastConfidence), 1, mostConfidence) div 100,
                 club.recentForm)
  if mood > lukewarm: 9 * mood div 5 - 30 else: 3 * mood div 5 + 30

func countWilling(contest: var Contest; side: MatchSide): int =
  ## How many fans of a side want to come.
  result = contest.countLoyal(side)
  if contest.competition.kind == league: result = result * contest.findLeagueShare(side) div 10_000
  result = result * contest.clubOf(side).findMood div 100
  result = result * (95 + contest.random.below(10)) div 100

func divideGround(contest: Contest): array[MatchSide, int] =
  if not contest.isAtHome(homeSide): neutralShares
  elif contest.competition.kind == league: leagueShares
  else: cupShares

func fillGround*(contest: var Contest) =
  ## Let the fans come.
  let id = contest.match.competition.get
  let isMixed = contest.game.isOneOf(id, tournaments)
  let capacity = contest.game.clubs[contest.match.venue].capacity
  let shares = contest.divideGround
  for side in MatchSide:
    contest.team(side).fans =
      if isMixed: capacity div 2
      else: min(contest.countWilling(side),
                shares[side] * capacity div (shares[homeSide] + shares[awaySide]))
  if contest.game.isGreatFinal(id, contest.match.rules):
    for team in contest.match.teams.mitems: team.fans = max(2 * team.fans, leastCrowdAtFinal)
  let seats = capacity - contest.random.upTo(capacity div 25)
  contest.match.attendance =
    min(contest.team(homeSide).fans + contest.team(awaySide).fans, seats)

func takeMoney*(contest: var Contest) =
  ## Let the fans pay, each side to its own club. Matches of national teams bring clubs nothing.
  if contest.competition.kind == international: return
  let standing = contest.clubOf(homeSide).standing
  for side in MatchSide:
    var payers = contest.team(side).fans
    if side == homeSide and contest.isAtHome(homeSide) and contest.competition.kind == league:
      payers = max(0, payers - contest.clubOf(side).ticketHolders)
    contest.clubOf(side).accounts[gateReceipts] +=
      (if contest.isAtHome(homeSide): float(payers) * float(standing) * pricePerStanding
       else: float(payers) * neutralPrice)

func countMatch*(contest: var Contest) =
  ## Note that both clubs have played once more.
  for side in MatchSide:
    template club: untyped = contest.clubOf(side)
    if club.matchesToProve != 0: dec club.matchesToProve
    inc club.matchesPlayed
