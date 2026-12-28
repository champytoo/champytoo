## The attributes that the database does not know of a player, made up when a game begins: they are
## about those of the player who is most like him.

import ../[bugs, games, random]
import profiles

const
  picks = 501 ## so many others are looked at before one is chosen
  spread = 3
  mostAttribute = attributeLimits.b
  leastAverage = 10
  averaged = 22 ## attributes, with the one that is nobody's
  keeperHasNone = {creativity, dribbling, flair, offTheBall, shooting}
  keeperHasSome = [(heading, 10), (positioning, 10), (tackling, 15)]
  neverRaised = {bigOccasion, consistency}

type
  Completion = object
    ## The attributes of a player while they are made up.
    own: Profile
    nobodys: int
      ## The original's list of attributes has a place between adaptability and playing off the ball
      ## that belongs to none. It counts like the others, so it changes what becomes of them.

func pickOther(others: Others; self: PlayerId; random: var Random): PlayerId =
  ## Anybody but the player himself.
  while true:
    result = PlayerId(random.below(others.count))
    if result != self: return

func findAlike(others: Others; self: PlayerId; own: Profile; random: var Random): Profile =
  ## The most alike of many players from the same part of the world, or from anywhere if there is
  ## none.
  var best = -1
  var flank = Fit(0)
  result = Profile()
  for isAnywhere in [false, true]:
    for pick in 1 .. picks:
      let other = others.look(others.pickOther(self, random))
      if not isAnywhere and other.region != own.region: continue
      flank = other.flankAfter(flank)
      let difference = own.difference(other, flank)
      if best < 0 or difference < best: (result, best) = (other, difference)
    if best >= 0: return

func prepareKeeper(own: var Profile) =
  ## A goalkeeper cannot do what only the others need, and is not bad at what he needs.
  for attribute in keeperHasNone: own.attributes[attribute] = 1
  for (attribute, least) in keeperHasSome:
    own.attributes[attribute] = max(least, own.attributes[attribute])

func fill(value: var int; model: int; random: var Random) =
  ## Make up a missing number that is about the model's.
  if value notin attributeLimits:
    value = clamp(model + random.swing(spread), attributeLimits.a, attributeLimits.b)

func fillAll(completion: var Completion; model: Profile; nobodysModel: int; random: var Random) =
  for attribute in Attribute:
    if attribute == consistency: completion.own.morale.fill(model.morale, random)
    if attribute == offTheBall: completion.nobodys.fill(nobodysModel, random)
    completion.own.attributes[attribute].fill(model.attributes[attribute], random)

func average(completion: Completion): int =
  result = completion.nobodys
  for attribute, value in completion.own.attributes:
    if attribute notin neverRaised: result += value
  result = result div averaged

func highest(completion: Completion): int =
  result = completion.nobodys
  for attribute, value in completion.own.attributes:
    if attribute notin neverRaised: result = max(result, value)

func stretch(completion: var Completion; fixed: set[Attribute]; random: var Random) =
  ## Let the best attribute become about 20, and the others grow in proportion.
  let factor = 200 div completion.highest + 1 # in tenths
  func grow(value: int; random: var Random): int =
    max(1, min(mostAttribute, value * factor div 10 - random.below(4)))
  for attribute in Attribute:
    if attribute == offTheBall: completion.nobodys = completion.nobodys.grow(random)
    if attribute notin fixed:
      completion.own.attributes[attribute] = completion.own.attributes[attribute].grow(random)

func raiseAll(completion: var Completion; difference: int; fixed: set[Attribute]) =
  completion.nobodys = min(mostAttribute, completion.nobodys + difference)
  for attribute, value in completion.own.attributes.mpairs:
    if attribute notin fixed: value = min(mostAttribute, value + difference)

func lowerTalent(player: var Player; missing: int; random: var Random) =
  ## Whoever has poor attributes is less good than he seemed.
  player.ability = max(1, player.ability - random.below(10 * missing))
  player.potential = max(player.ability, player.potential - random.below(10 * missing))

func completeAttributes*(player: var Player; id: PlayerId; others: Others; isNewGame: bool;
                         kept: set[Bug]; random: var Random) =
  ## Make up all that is missing, and raise the attributes of somebody who has too few good ones.
  ## With `lowTechnique` that leaves out his technique.
  var completion = Completion(own: others.look(id))
  template own: untyped = completion.own
  own.positions = player.positions
  own.sides = player.sides
  own.attributes = player.attributes
  let isKeeper = own.positions[goalkeeper] != 0
  if isKeeper:
    own.prepareKeeper
    completion.nobodys = 1
  let model = others.findAlike(id, own, random)
  completion.fillAll(model, (if isNewGame: 2 * mostAttribute else: -mostAttribute), random)
  let fixed = neverRaised + (if lowTechnique in kept: {technique} else: {})
  var missing = leastAverage - completion.average
  if missing > 0:
    completion.stretch(fixed, random)
    player.lowerTalent(missing, random)
    missing = leastAverage - completion.average
    if missing > 0: completion.raiseAll(missing, fixed)
  player.attributes = own.attributes
  player.morale = own.morale
