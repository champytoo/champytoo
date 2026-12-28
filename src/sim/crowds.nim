## How many people come to a match, and what they pay.

import std/options
import competition_ranks, contests, distances, team_spirit, teams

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
  neutralPrice = 25.0 ## of a ticket on a ground that belongs to neither, before prices rose
  pricePerStanding = 0.1 ## so much more costs a ticket for each point of a club's standing

func isAtHome(contest: Contest): bool =
  contest.game.isAtHome(contest.team(homeSide).club.get, contest.match.venue)

func kind(contest: Contest): CompetitionKind =
  contest.game.competitions[contest.match.competition.get].kind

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
  if not contest.isAtHome: return everybody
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
  if contest.kind == league: result = result * contest.findLeagueShare(side) div 10_000
  result = result * contest.clubOf(side).findMood div 100
  result = result * (95 + contest.random.below(10)) div 100

func isTournament(contest: Contest): bool =
  ## Do all of its matches take place in one country, before a mixed crowd?
  contest.match.competition.get in [contest.game.famous[worldCup],
                                    contest.game.famous[europeanChampionship]]

func divideGround(contest: Contest): array[MatchSide, int] =
  if not contest.isAtHome: neutralShares
  elif contest.kind == league: leagueShares
  else: cupShares

func fillGround*(contest: var Contest) =
  ## Let the fans come.
  let capacity = contest.game.clubs[contest.match.venue].capacity
  let shares = contest.divideGround
  for side in MatchSide:
    contest.team(side).fans =
      if contest.isTournament: capacity div 2
      else: min(contest.countWilling(side),
                shares[side] * capacity div (shares[homeSide] + shares[awaySide]))
  if contest.game.isGreatFinal(contest.match.competition.get, contest.match.rules):
    for team in contest.match.teams.mitems: team.fans = max(2 * team.fans, leastCrowdAtFinal)
  let seats = capacity - contest.random.upTo(capacity div 25)
  contest.match.attendance =
    min(contest.team(homeSide).fans + contest.team(awaySide).fans, seats)

func takeMoney*(contest: var Contest) =
  ## Let the fans pay, each side to its own club. Matches of national teams bring clubs nothing.
  if contest.kind == international: return
  let priceLevel = contest.game.priceLevel
  let standing = contest.clubOf(homeSide).standing
  for side in MatchSide:
    var payers = contest.team(side).fans
    if side == homeSide and contest.isAtHome and contest.kind == league:
      payers = max(0, payers - contest.clubOf(side).ticketHolders)
    contest.clubOf(side).accounts[gateReceipts] +=
      (if contest.isAtHome: float(payers) * priceLevel * float(standing) * pricePerStanding
       else: float(payers) * priceLevel * neutralPrice)

func countMatch*(contest: var Contest) =
  ## Note that both clubs have played once more. After much success a manager can have more matches
  ## to prove himself in than fit into a byte. The number is below 0 then, and the original counts
  ## on from there.
  for side in MatchSide:
    template club: untyped = contest.clubOf(side)
    if club.matchesToProve != 0: club.matchesToProve = wrapByte(club.matchesToProve - 1)
    inc club.matchesPlayed
