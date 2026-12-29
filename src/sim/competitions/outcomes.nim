## What results and places in a table bring to teams: titles, promotion, places in Europe and money.

import std/[math, options]
import ../[clubs, games, lists, random, teams]
import ../clubs/finances
import ../matches/matches
import ../players/morale
import competition_ranks

# --- Results ---
# What a result means in its competition: who is ahead, and whether that ends anything.

type Consequence* = enum
  ## What follows from a match.
  countsInTable
  staysOpen ## a first leg, or a friendly match
  needsReplay
  winsPlayoff ## what that brings is up to the competition it belongs to
  winsTie
  winsCup

func leadOf*(match: Match; side: MatchSide): int =
  ## By how much a team is ahead with the first leg. Penalties and away goals count as one more.
  const winners: array[MatchSide, set[Decision]] =
    [{homeByAwayGoals, homeByPenalties}, {awayByAwayGoals, awayByPenalties}]
  func count(side: MatchSide): int =
    match.teams[side].goalsInTie + ord(match.decision in winners[side])
  side.count - side.other.count

func winner*(match: Match): MatchSide =
  ## Who goes on. If nobody is ahead, as when a trophy is shared, the away team counts as first.
  if match.leadOf(homeSide) > 0: homeSide else: awaySide

func isLevelOnTheDay*(match: Match): bool =
  match.teams[homeSide].goals == match.teams[awaySide].goals

func findConsequence*(game: Game; match: Match): Consequence =
  ## Leagues and groups have tables; in all else somebody wins, at the latest after a replay.
  const replays = {replay, extraTimeAndReplay}
  let (id, number) = (match.competition.get, match.round)
  let round = game.round(id, number)
  if game.isInTable(id, number): countsInTable
  elif round.leg == firstLeg or id in game.friendlies: staysOpen
  elif match.isLevelOnTheDay and round.afterDraw in replays: needsReplay
  elif game.isPlayoff(id, number): winsPlayoff
  elif game.isFinal(id, number): winsCup
  else: winsTie

func dayOfReplay*(game: Game; match: Match): Date =
  ## A Wednesday, a week or more from now. After a semi-final or a final it
  ## can be this week or even today, though nobody plays twice on a day: whoever arranges the match
  ## finds another day then.
  const daysToPrepare = 7
  let (id, number) = (match.competition.get, match.round)
  result = game.today.get
  if not game.round(id, number).isSemiFinal and not game.isFinal(id, number):
    result = result.daysLater(daysToPrepare)
  while result.weekday != wednesday: result = result.dayAfter

# --- Season outcomes ---
# What it means for a club to win a league, to be promoted or relegated, and to come through a
# group of a cup or not: for its players, its manager and its board.

type
  Success* = enum
    ## What a league can bring. The first of a lower division goes up too.
    title, divisionTitle, promotion
  Outcome* = object
    ## What the club and its manager hear of it.
    confidence*: int ## that the board has gained or lost

const
  leastRaise = 100 ## for a week
  mostRaises = 3 ## times the wage
  promotedReputation = 2
  (titlePoints, divisionPoints) = (5000, 2500) ## of a manager, times the standard of the division
  nationalPointsFactor = 4
  (titleConfidence, promotionConfidence) = (500, 250) ## times the importance of the division
  matchesForPromotion: array[Success, int] = [3, 3, 2] ## to prove himself, times the importance
  stagnation = 30 ## one of so many clubs that miss a title loses some of its name

func mostRaise(game: Game; standard: int): int =
  ## The most that a contract adds to a wage after a success, unless that is less than the least.
  ## The third power of the standard was meant. But `standard ^ 3` flips two bits of it in the
  ## original's language, so that every rise is the least one.
  if fullBonuses in game.choices: standard ^ 3 else: standard xor 3

func findRaise(game: Game; player: Player; standard: int): float =
  ## By how much a contract raises the wage after a success.
  roundDown(float(max(leastRaise, min(mostRaises * int(player.wage), game.mostRaise(standard)))))

func rewardPlayers(game: var Game; id: ClubId; bonus: Bonus; standard: int) =
  ## Raise the wages of those whose contracts say so.
  for i in 0 ..< game.clubs[id].squadSize:
    let member = game.clubs[id].squad[i]
    if member.isNone: continue
    template player: untyped = game.players[member.get]
    if not player.isContractOver and bonus in player.bonuses:
      player.wage += game.findRaise(player, standard)

func moveSquad(game: var Game; id: ClubId; change: int; random: var Random) =
  ## Change the morale of all players of a team. For those who belong to another club, as in a
  ## national team, the manager there counts.
  for i in 0 ..< game.clubs[id].squadSize:
    let member = game.clubs[id].squad[i]
    if member.isSome:
      template player: untyped = game.players[member.get]
      let motivation = if player.club.isSome: game.motivationFor(player.club.get) else: none(int)
      player.changeMorale(change, player.age(game.today.get), motivation, random)

func praiseManager*(game: var Game; id: ClubId; points: int) =
  ## Count something for the manager of a team. National teams count more.
  let manager = game.clubs[id].manager
  if manager.isNone: return
  let gained = points * (if game.isNational(id): nationalPointsFactor else: 1)
  game.managers[manager.get].points += gained
  game.managers[manager.get].monthPoints += gained

func praiseDivisionTitle*(game: var Game; id: ClubId; division: CompetitionId) =
  ## Count the title of a lower division for a manager.
  game.praiseManager(id, divisionPoints * game.competitions[division].standard)

func impress(game: var Game; id: ClubId; competition: CompetitionId) =
  ## A success above its standing makes a team better known for a while.
  if game.clubs[id].reputation < game.competitions[competition].standard:
    game.clubs[id].extraReputation = 1

func disappoint*(game: var Game; id: ClubId; competition: CompetitionId; random: var Random) =
  ## A team that was good enough and did not win can lose some of its name: a national team always,
  ## a club seldom, and only one of a highest division.
  template club: untyped = game.clubs[id]
  if club.reputation < game.competitions[competition].standard or club.extraReputation != 0: return
  if not game.isNational(id) and (game.findTier(id) != 0 or not random.isOneIn(stagnation)): return
  club.extraReputation = -1

func succeed*(game: var Game; id: ClubId; division: CompetitionId; success: Success;
              random: var Random): Outcome =
  ## A club has won a title or promotion.
  template club: untyped = game.clubs[id]
  let (standard, importance) = (game.competitions[division].standard,
                                game.competitions[division].importance)
  let above = game.competitions[division].divisionAbove
  case success
  of title: game.rewardPlayers(id, domesticTrophyBonus, standard)
  of divisionTitle, promotion:
    game.rewardPlayers(id, promotionBonus, game.competitions[above.get].standard)
  game.moveSquad(id, importance, random)
  case success
  of title:
    game.impress(id, division)
    game.praiseManager(id, titlePoints * standard)
    result.confidence = titleConfidence * importance
  of divisionTitle, promotion:
    club.division = above
    club.reputation += promotedReputation
    if success == divisionTitle: game.praiseDivisionTitle(id, division)
    result.confidence = promotionConfidence * importance
  club.matchesToProve += matchesForPromotion[success] * importance
  club.changeConfidence(result.confidence)

func makeDue(game: var Game; id: ClubId; clause: ReleaseClause) =
  ## Players whose contracts say so may leave now.
  for i in 0 ..< game.clubs[id].squadSize:
    let member = game.clubs[id].squad[i]
    if member.isNone: continue
    template player: untyped = game.players[member.get]
    if not player.isContractOver and clause in player.clauses: player.dueClauses.incl clause

func missPromotion*(game: var Game; id: ClubId) = game.makeDue(id, nonPromotionRelease)
  ## A club cannot be promoted any more this season.

func isDivisionPlayed*(game: Game; division: CompetitionId): bool =
  ## Does it have a table? The clubs below the divisions of a country do not.
  game.competitions[division].groups != 0

func relegate*(game: var Game; id: ClubId; division: CompetitionId; random: var Random): Outcome =
  ## A club goes down. Out of the lowest division it takes nothing along.
  template club: untyped = game.clubs[id]
  let below = game.competitions[division].divisionBelow
  let importance = game.competitions[division].importance
  game.makeDue(id, relegationRelease)
  game.moveSquad(id, -importance, random)
  club.division = some(below)
  if game.isDivisionPlayed(below):
    club.reputation = min(club.reputation - promotedReputation,
                          game.competitions[division].standard)
  else: club.cash = 0
  result.confidence = -promotionConfidence * importance
  club.changeConfidence(result.confidence)

func welcome*(club: var Club; division: CompetitionId) =
  ## A club from below the divisions takes the place of one that went down there.
  const cashPerReputation = 100_000
  club.division = some(division)
  club.cash = float((club.reputation + 1) * cashPerReputation)

func weighStage*(game: Game; competition: CompetitionId): int =
  ## How much it counts to come through a stage, in percent. Early rounds of cups count less.
  const levels = [(64, 75), (32, 80), (16, 85), (8, 90), (4, 95)] ## teams left at least
  if not game.isMajor(competition) or
      game.isOneOf(competition, {worldCup, europeanChampionship}): return 100
  for (teams, weight) in levels:
    if game.competitions[competition].teamsLeft >= teams: return weight
  100

func comeThrough*(game: var Game; id: ClubId; competition: CompetitionId;
                  expected, places: int): Outcome =
  ## A team has survived a group. `expected` is the place that it should reach among all teams, or 0
  ## if nobody said so; so many `places` were enough.
  const (proofShare, points, confidence) = (90, 500, 100)
  template club: untyped = game.clubs[id]
  let weight = game.weighStage(competition)
  let (standard, importance) = (game.competitions[competition].standard,
                                game.competitions[competition].importance)
  if game.finalStageOf(competition).isSome: game.impress(id, competition)
  club.matchesToProve += importance * weight div proofShare
  game.praiseManager(id, standard * weight * points div 100)
  result = Outcome()
  if expected > 0 and expected > places:
    result.confidence = importance * weight * confidence div 100
    club.changeConfidence(result.confidence)

func goOut*(game: var Game; id: ClubId; competition: CompetitionId; expected, places: int;
            random: var Random): Outcome =
  ## A team has not survived a group.
  const confidence = -100
  game.disappoint(id, competition, random)
  result = Outcome()
  if expected in 1 .. places:
    result.confidence = confidence * game.competitions[competition].importance
    game.clubs[id].changeConfidence(result.confidence)

# --- Cup outcomes ---
# What it means for a team to win a cup, or to win a tie and go on: for its players, its manager
# and its board. Who goes out is above.

const
  (cupPoints, tiePoints) = (5000, 500) ## of a manager, times the standard of the cup
  confidence = 500 ## times the importance of the cup
  matchesToProve = 3 ## the same

func findRaise(game: Game; player: Player; cup: CompetitionId): float =
  ## By how much a contract raises the wage for a trophy.
  const (domesticShare, domesticMost) = (0.5, 250) ## of the wage, and times the standard
  const (europeanShare, europeanLeast) = (3.0, 100.0)
  let competition {.cursor.} = game.competitions[cup]
  if competition.kind == domesticCup:
    min(player.wage * domesticShare, float(competition.standard * domesticMost))
  else: max(min(player.wage * europeanShare, float(game.mostRaise(competition.standard))),
           europeanLeast)

func rewardPlayers(game: var Game; id: ClubId; cup: CompetitionId) =
  ## Raise the wages of those whose contracts say so. National teams pay none.
  let bonus = case game.competitions[cup].kind
    of domesticCup: domesticTrophyBonus
    of european: europeanTrophyBonus
    of league, international: return
  for i in 0 ..< game.clubs[id].squadSize:
    let member = game.clubs[id].squad[i]
    if member.isNone: continue
    template player: untyped = game.players[member.get]
    if not player.isContractOver and bonus in player.bonuses:
      player.wage = roundDown(player.wage + game.findRaise(player, cup))

func winCup*(game: var Game; id: ClubId; cup: CompetitionId; random: var Random): Outcome =
  ## A team has won the final.
  template club: untyped = game.clubs[id]
  let (standard, importance) = (game.competitions[cup].standard, game.competitions[cup].importance)
  game.rewardPlayers(id, cup)
  game.moveSquad(id, importance, random)
  game.impress(id, cup)
  game.praiseManager(id, cupPoints * standard)
  result.confidence = confidence * importance
  club.changeConfidence(result.confidence)
  club.matchesToProve += matchesToProve * importance

func winTie*(game: var Game; id: ClubId; cup: CompetitionId; expected, teamsLeft: int): Outcome =
  ## A team goes on, and so many are left in the cup. The board only cares about a team that has
  ## come further than it should: `expected` is how many would be left then, or 0 if nobody said so.
  const proofShare = 90
  template club: untyped = game.clubs[id]
  let weight = game.weighStage(cup)
  let importance = game.competitions[cup].importance
  game.praiseManager(id, game.competitions[cup].standard * weight * tiePoints div 100)
  result = Outcome()
  if expected > 0 and expected > teamsLeft:
    result.confidence = importance * weight
    club.changeConfidence(result.confidence)
    club.matchesToProve += importance * weight div proofShare

# --- Prizes ---
# The money that teams get for how they do.

type
  PrizeReason* = enum
    reachedRound, wonPoints, finishedAt, sharedTitle, wonTitle
  Prize* = object
    amount*: float
    competition*: CompetitionId
    case reason*: PrizeReason
    of reachedRound: round*: int
    of wonPoints:
      points*: int ## of a win or a draw
      matchRound*: int ## that they were won in
    of finishedAt: place*: int ## from 1
    of sharedTitle, wonTitle: discard

func take*(club: var Club; prize: Prize) = club.accounts[prizeMoney] += prize.amount
