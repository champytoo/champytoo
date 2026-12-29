## What a result does for each of the two teams, whatever it means in its competition.

import std/options
import ../[clubs, games, teams]
import ../clubs/[club_records, neighbors]
import ../competitions/[competition_ranks, outcomes]
import matches

# --- Recent form ---
# How a club has done lately.

func followedBy(form: Form; latest: int): Form =
  result[0] = latest
  for i in 1 .. high(form): result[i] = form[i - 1]

func noteForm*(club: var Club; isAtHome: bool; value: int) =
  ## Put what the latest match was worth before the others, of which the oldest is forgotten.
  if isAtHome: club.homeForm = club.homeForm.followedBy(value)
  else: club.awayForm = club.awayForm.followedBy(value)
  club.recentForm = 0
  for form in [club.homeForm, club.awayForm]:
    for worth in form: club.recentForm += abs(worth)

# --- Match verdicts ---
# What a result does for each of the two teams, whatever it means in its competition: for its form,
# its board, its manager and its books.

type
  Verdict* = object
    change*: int ## of the board's confidence, as it is told
    confidence*: int ## and as it is
  Shock* = enum
    ## A defeat that nobody has expected.
    noShock, shockDefeat, giantKilling

const
  eveningStages = {quarterFinal, semiFinal, final} ## in one match, or the first of two
  phaseStages = {championsLeagueStage, firstPhase, secondPhase}

func countsForCountry*(game: Game; id: CompetitionId): bool =
  ## Does a match there give a team points for the cups of the next years?
  const wanted = {championsLeague .. uefaCup, worldCup, worldCupQualifiers, europeanChampionship,
                  europeanQualifiers}
  for competition in wanted:
    if game.famous[competition] == id: return true
  false

func pointsForCountry*(game: Game; match: Match; side: MatchSide): int =
  ## Late rounds give one point more, and to begin with a phase of groups two.
  let (goals, others) = (match.teams[side].goals, match.teams[side.other].goals)
  result = if goals > others: 2 elif goals == others: 1 else: 0
  let (id, number) = (match.competition.get, match.round)
  let round = game.round(id, number)
  if round.stage in eveningStages and round.leg in {singleMatch, firstLeg}: inc result
  elif round.stage in phaseStages and
      (number == 0 or game.round(id, number - 1).stage != round.stage): result += 2

func noteForm*(game: var Game; match: Match; side: MatchSide) =
  let (goals, others) = (match.teams[side].goals, match.teams[side.other].goals)
  let id = match.teams[side].club.get
  let worth = if goals > others: winForm
              elif goals < others: lossForm
              elif goals > 0: scoreDrawForm
              else: goallessForm
  game.clubs[id].noteForm(isAtHome = side == homeSide and game.isAtHome(id, match.venue), worth)

func homeAdvantage(game: Game; match: Match; side: MatchSide): int =
  ## 1 if only this team is at home, and -1 if only the other one is.
  template isAtHome(side: MatchSide): bool = game.isAtHome(match.teams[side].club.get, match.venue)
  ord(side.isAtHome) - ord(side.other.isAtHome)

func judge*(game: Game; match: Match; side: MatchSide): Verdict =
  ## How content the board is with a result. It minds more against a weak team, at home and in an
  ## important match, but is never disappointed by a win.
  const
    (perStanding, perGoal) = (20, 150)
    groundWorth = 10 ## as a difference in standing
    (standingWeight, goalWeight, allWeights) = (3, 7, 10)
    fullImportance = 10
    (told, felt) = (2, 3)
  let (mine, theirs) = (match.teams[side], match.teams[side.other])
  let lead = mine.goals - theirs.goals
  let hardship = theirs.standing - mine.standing - groundWorth * game.homeAdvantage(match, side)
  result.change = (standingWeight * perStanding * hardship + goalWeight * perGoal * lead) div
    allWeights
  if lead > 0: result.change = max(result.change, 0)
  elif lead < 0: result.change = min(result.change, 0)
  if mine.importance < fullImportance:
    result.change = result.change * mine.importance div fullImportance
  result.confidence = result.change * felt div told

func isWorthTelling*(match: Match; side: MatchSide): bool =
  ## A board says nothing about a match that has gone one way while the tie went the other.
  cmp(match.teams[side].goals, match.teams[side.other].goals) == cmp(match.leadOf(side), 0)

func findShock*(game: Game; match: Match; side: MatchSide; verdict: Verdict): Shock =
  ## Is it bad enough for a team that is good enough?
  const (leastChange, goodStanding, greatStanding) = (-500, 120, 150)
  let (id, other) = (match.teams[side].club.get, match.teams[side.other].club.get)
  if verdict.change >= leastChange or match.leadOf(side) >= 0: return noShock
  let standing = game.clubs[id].standing
  if standing <= greatStanding and (standing < goodStanding or not game.isPlayed(id)):
    return noShock
  let cup = match.competition.get
  let isKnockedOut = game.competitions[cup].kind == domesticCup and
    game.round(cup, match.round).leg != firstLeg
  if isKnockedOut and game.findTier(other) > game.findTier(id): giantKilling else: shockDefeat

func isHomeDefeat*(game: Game; match: Match; side: MatchSide): bool =
  ## Was it lost at home, and not only after penalties?
  game.homeAdvantage(match, side) > 0 and not match.isLevelOnTheDay

func managerPoints*(game: Game; match: Match; side: MatchSide): int =
  ## What a match counts for the manager. Good opponents and good competitions make it worth more.
  const
    (forWin, forDraw) = (900, 300)
    (perGoal, perShotOnTarget, perShotOffTarget, perCorner) = (50, 20, 10, 5)
    scale = 100_000
  let (mine, theirs) = (match.teams[side], match.teams[side.other])
  let played = (if mine.goals > theirs.goals: forWin elif mine.goals == theirs.goals: forDraw
                else: 0) +
    perGoal * mine.goals + perShotOnTarget * mine.shotsOnTarget +
    perShotOffTarget * mine.shotsOffTarget + perCorner * mine.corners
  let id = match.competition.get
  game.competitions[id].standard * played * game.clubs[theirs.club.get].standing *
    game.weighStage(id) div scale

func isClearer(margin, most, bestMargin, bestMost: int): bool =
  margin > 0 and (margin > bestMargin or margin == bestMargin and most > bestMost)

func noteScore*(book: var SeasonBook; game: Game; match: Match; side: MatchSide) =
  ## See if it is the highest win or defeat of the season.
  let (goals, others) = (match.teams[side].goals, match.teams[side.other].goals)
  let today = game.today.get
  let score = ScoreRecord(
    occasion: Occasion(day: today.day, month: today.month, season: game.season,
                       competition: match.competition.get, round: match.round,
                       opponent: match.teams[side.other].club.get),
    goalsFor: goals, goalsAgainst: others, ground: match.venue)
  template win: untyped = book.biggestWin
  template defeat: untyped = book.biggestDefeat
  if isClearer(goals - others, goals, win.goalsFor - win.goalsAgainst, win.goalsFor): win = score
  if isClearer(others - goals, others, defeat.goalsAgainst - defeat.goalsFor, defeat.goalsAgainst):
    defeat = score
