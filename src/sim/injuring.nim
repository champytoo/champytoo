## How a player gets hurt, and what it does to him.

import std/options
import games, injuries, morale, profiles, random, teams

type
  Area* = enum
    ## Where a blow lands. A goalkeeper is always hurt in the upper half.
    lowerHalf, upperHalf
  Accident* = object
    area*: Area
    injury*: Option[Injury] ## none if chance decides
    days*: Option[tuple[least, spread: int]] ## none for as long as the injury mostly lasts
    isInMatch*: bool ## where nobody falls ill
  Exchange* = object
    ## Somebody becomes as good as the injured player was, who becomes as good as he was.
    player*: PlayerId
    ability*: int

const
  areaParts: array[Area, set[BodyPart]] = [{wholeBody .. back}, {groin .. head}]
  attempts = 80
  oldestWithShinSplints = 24
  weights: array[Severity, int] = [8, 15, 55, 105] ## the greater, the rarer
  weakSpotShare = 5
  blows = [(360, -20), (180, -15), (90, -10), (30, -5), (0, -3)] ## to the morale, by the days
  searches = 100

func canHave(player: Player; injury: Injury; accident: Accident; age: int): bool =
  let part = injury.bodyPart
  let isKeeper = player.positions[goalkeeper] > 0
  part in areaParts[if isKeeper: upperHalf else: accident.area] and
    not (accident.isInMatch and part == wholeBody) and (isKeeper or part != hand) and
    (injury != shinSplints or age <= oldestWithShinSplints)

func drawPossible(player: Player; accident: Accident; age: int; random: var Random): Injury =
  ## Any injury that he can have now.
  while true:
    let number = random.below(80)
    if number in ord(cold) .. ord(fracturedSkull):
      result = Injury(number)
      if player.canHave(result, accident, age): return

func drawInjury(player: Player; accident: Accident; age: int; random: var Random): Injury =
  ## The luckiest of many injuries: mostly a light one, or the one that he always gets.
  var least = high(int)
  for attempt in 1 .. attempts:
    let injury = player.drawPossible(accident, age, random)
    var weight = weights[injuryKinds[injury].severity]
    if injury == player.weakSpot: weight = max(2, weight div weakSpotShare)
    let luck = random.below(weight)
    if luck < least: (result, least) = (injury, luck)

func moraleBlow(days: int): int =
  for (least, blow) in blows:
    if days >= least: return blow

func hasSimilarFuture(game: Game; player: Player; other: Profile): bool =
  ## Could the two change places, the other being a little less good now?
  player.ability - other.ability in 10 .. 50 and
    player.ability <= other.potential and other.ability <= player.potential and
    game.isNationPlayed(player.nation.get) == game.isNationPlayed(other.nation.get)

func findSuccessor(game: Game; id: PlayerId; player: Player; others: Others;
                   random: var Random): Option[PlayerId] =
  ## Somebody who can become as good as the player was. The last search is always in vain.
  for search in 1 .. searches:
    let other = PlayerId(random.below(others.count))
    if other != id and game.hasSimilarFuture(player, others.look(other)):
      return if search < searches: some(other) else: none(PlayerId)

func neverRecover(game: Game; id: PlayerId; player: var Player; others: Others;
                  random: var Random): Option[Exchange] =
  ## Let him never be as good again, and somebody else in his place, so that the game has as many
  ## good players as before.
  let successor = game.findSuccessor(id, player, others, random)
  if successor.isSome:
    result = some(Exchange(player: successor.get, ability: player.ability))
    player.ability = others.look(successor.get).ability
  player.endsCareer = random.below(100) <= 25

func motivationFor*(game: Game; club: ClubId): Option[int] =
  ## How well the manager of a club motivates, if he is not a person who plays.
  let manager = game.clubs[club].manager
  if manager.isSome and not game.isLedByHuman(club): some(game.managers[manager.get].motivation)
  else: none(int)

func injure*(game: Game; id: PlayerId; player: var Player; accident: Accident; others: Others;
             random: var Random): Option[Exchange] =
  ## Let something happen to a player. Now and then he never recovers from it, more likely if it
  ## lasts long.
  let age = player.age(game.today.get)
  let injury = if accident.injury.isSome: accident.injury.get
               else: player.drawInjury(accident, age, random)
  let kind = injuryKinds[injury]
  if kind.comesBack and injury.bodyPart != wholeBody and random.isOneIn(50):
    if accident.days.isNone: player.weakSpot = injury
  let days = accident.days.get((kind.least, kind.spread))
  player.injury = injury
  player.daysInjured = days.least + random.below(days.spread)
  player.isHurtInMatch = accident.isInMatch
  player.isInjuryKnown = false
  player.changeMorale(player.daysInjured.moraleBlow, age, game.motivationFor(player.club.get),
                      random)
  if random.isOneIn(430 - min(player.daysInjured, 399)):
    result = game.neverRecover(id, player, others, random)
