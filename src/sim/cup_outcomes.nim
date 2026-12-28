## What it means for a team to win a cup, or to win a tie and go on: for its players, its manager
## and its board. Who goes out is in `season_outcomes.nim`.

import std/options
import amounts, distances, games, random, season_outcomes

const
  (cupPoints, tiePoints) = (5000, 500) ## of a manager, times the standard of the cup
  confidence = 500 ## times the importance of the cup
  matchesToProve = 3 ## the same

func findRaise(game: Game; player: Player; cup: CompetitionId): float =
  ## By how much a contract raises the wage for a trophy. For European ones it was meant to depend
  ## on the third power of the standard, but `standard ^ 3` flips two bits of it in the original's
  ## language, so that it is always the least.
  const (domesticShare, domesticMost) = (0.5, 250) ## of the wage, and times the standard
  const (europeanShare, europeanLeast) = (3.0, 100.0)
  let competition {.cursor.} = game.competitions[cup]
  if competition.kind == domesticCup:
    min(player.wage * domesticShare, float(competition.standard * domesticMost))
  else: max(min(player.wage * europeanShare, float(competition.standard xor 3)), europeanLeast)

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
  club.matchesToProve = wrapByte(club.matchesToProve + matchesToProve * importance)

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
    club.matchesToProve = wrapByte(club.matchesToProve + importance * weight div proofShare)
