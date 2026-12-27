## What it means for a club to win a league, to be promoted or relegated, and to come through a
## group of a cup or not: for its players, its manager and its board.

import std/[math, options]
import amounts, competition_ranks, games, morale, random, teams

type
  Success* = enum
    ## What a league can bring. The first of a lower division goes up too.
    title, divisionTitle, promotion
  Outcome* = object
    ## What the club and its manager hear of it.
    confidence*: int ## that the board has gained or lost
    prize*: float

const
  leastRaise = 100.0 ## for a week, at the prices of the first season
  mostRaises = 3.0 ## times the wage
  promotedReputation = 2
  (titlePoints, divisionPoints) = (5000, 2500) ## of a manager, times the standard of the division
  nationalPointsFactor = 4
  (titleConfidence, promotionConfidence) = (500, 250) ## times the importance of the division
  matchesForPromotion: array[Success, int] = [3, 3, 2] ## to prove himself, times the importance
  stagnation = 30 ## one of so many clubs that miss a title loses some of its name
  promotionPrizes: array[FamousCompetition, float] = block:
    var prizes: array[FamousCompetition, float] ## by the division that a club comes into
    prizes[englishPremier] = 5e6
    prizes[italianFirst] = 2e6
    prizes[spanishFirst] = 2e6
    prizes[germanFirst] = 1e6
    for division in [portugueseFirst, frenchFirst, scottishFirst]: prizes[division] = 2.5e5
    prizes

func wrapSmall*(number: int): int = floorMod(number + 128, 256) - 128
  ## The original keeps some numbers in eight bits.

func moneyFor*(game: Game; division: CompetitionId): float =
  ## What a club gets for having played in a division, or for coming up into it.
  for famous, prize in promotionPrizes:
    if prize > 0 and game.famous[famous] == division: return prize * game.priceLevel

func findRaise(player: Player; standard: int; priceLevel: float): float =
  ## By how much a contract raises the wage after a success. It was meant to depend on the third
  ## power of the standard, but `standard ^ 3` flips two bits of it in the original's language, so
  ## that it is always the least.
  let least = int(leastRaise * priceLevel)
  let share = int(float(standard xor 3) * priceLevel)
  roundDown(float(max(least, min(int(mostRaises) * int(player.wage), share))))

func rewardPlayers(game: var Game; id: ClubId; bonus: Bonus; standard: int) =
  ## Raise the wages of those whose contracts say so.
  for i in 0 ..< game.clubs[id].squadSize:
    let member = game.clubs[id].squad[i]
    if member.isNone: continue
    template player: untyped = game.players[member.get]
    if not player.isContractOver and bonus in player.bonuses:
      player.wage += player.findRaise(standard, game.priceLevel)

func moveSquad*(game: var Game; id: ClubId; change: int; random: var Random) =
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

func impress*(game: var Game; id: ClubId; competition: CompetitionId) =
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
    if success == divisionTitle: game.praiseManager(id, divisionPoints * standard)
    else: result.prize = game.moneyFor(above.get)
    result.confidence = promotionConfidence * importance
  club.matchesToProve = wrapSmall(club.matchesToProve + matchesForPromotion[success] * importance)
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

func welcome*(club: var Club; division: CompetitionId; priceLevel: float) =
  ## A club from below the divisions takes the place of one that went down there.
  const cashPerReputation = 100_000
  club.division = some(division)
  club.cash = float(cashPerReputation) * priceLevel +
              float(club.reputation * cashPerReputation) * priceLevel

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
  club.matchesToProve = wrapSmall(club.matchesToProve + importance * weight div proofShare)
  game.praiseManager(id, standard * weight * points div 100)
  if expected > 0 and expected > places:
    result.confidence = importance * weight * confidence div 100
    club.changeConfidence(result.confidence)

func goOut*(game: var Game; id: ClubId; competition: CompetitionId; expected, places: int;
            random: var Random): Outcome =
  ## A team has not survived a group.
  const confidence = -100
  game.disappoint(id, competition, random)
  if expected in 1 .. places:
    result.confidence = confidence * game.competitions[competition].importance
    game.clubs[id].changeConfidence(result.confidence)
