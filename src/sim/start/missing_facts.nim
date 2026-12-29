## What the database does not know of a player, made up when a game begins.

import ../[bugs, calendar, games, lists, players, random, teams]
import ../teams/formations
import profiles

# --- Missing attributes ---
# The attributes that the database does not know of a player, made up when a game begins: they are
# about those of the player who is most like him.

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

# --- Missing talent ---
# How good a player is of whom the database does not know it, made up when a game begins. It
# depends on how good his club and his country are, on his age, and on luck.

type Origin = object
  ## Where a player comes from, as far as it says how good he is.
  club*: int ## its standing, as for the country
  nation*: int
  level*: int ## of both, from 1 to 20

const
  greatTalent = -1 ## instead of the potential of somebody who may become one of the best
  ordinaryPotential = 140
  highestLevel = 20
  talentLimits = 1 .. 200
  consistencyLimits = 1 .. 20
  potentials: array[1 .. highestLevel, int] = [5, 8, 10, 15, 20, 25, 33, 45, 65, 90, 110, 127, 135,
    142, 149, 155, 161, 166, 171, 175] ## of somebody from a place of each level
  scatter = 30 ## how far from it he can be

func clubCounts(game: Game; player: Player): bool =
  ## Does the club say more about a player than the country does?
  let club = player.club.get
  game.isPlayed(club) or
    (club in game.waysOut or some(club) == game.nonLeague) and game.isBritish(player.nation.get)

func findOrigin*(game: Game; player: Player; random: var Random): Origin =
  ## How good the club and the country of a player are. One without a real club gets one by luck.
  let club = player.club.get
  result.club = game.clubs[club].standing
  result.nation = game.clubs[player.nation.get].standing
  let clubLevel = if club in game.standIns: random.below(16) + 5 else: result.club div 10
  let nationLevel = result.nation div 10
  let (more, less) = if game.clubCounts(player): (clubLevel, nationLevel)
                     else: (nationLevel, clubLevel)
  result.level = clamp((3 * more + less) div 4, 1, highestLevel)

func drawGreatLevel(least: int; random: var Random): int =
  ## The level of somebody who may become one of the best.
  if random.isOneIn(2): return highestLevel
  max(least, if not random.isOneIn(6): 16 + random.below(4)
             elif not random.isOneIn(3): 13 + random.below(5)
             else: 8 + random.below(11))

func drawLevel(least: int; random: var Random): int =
  ## The level of anybody else, who is mostly like the place that he comes from.
  if random.isOneIn(2): max(least, 4 + random.below(12))
  elif random.isOneIn(5): max(least, 13 + random.below(8))
  elif random.isOneIn(200): highestLevel
  else: least

func completePotential(player: var Player; origin: var Origin; random: var Random) =
  ## Draw how good he can become, if that is not known, and for one in three even so.
  if player.potential in talentLimits and not random.isOneIn(3): return
  let isLucky = random.isOneIn(15)
  let isGreat = player.potential > ordinaryPotential or player.potential == greatTalent
  origin.level = if isLucky or isGreat: origin.level.drawGreatLevel(random)
                 else: origin.level.drawLevel(random)
  let drawn = potentials[origin.level] + random.swing(scatter)
  player.potential = max(1, max(player.ability, min(talentLimits.b, drawn)))

func drawShortfall(age: int; origin: Origin; random: var Random): int =
  ## How much worse than he could be somebody is, who is not at his best age. A good club has
  ## players who are nearer to it.
  let bestAge = random.below(6) + 24
  if age != bestAge:
    let limit = (highestLevel - origin.club div 10) div 2
    return abs(bestAge - age) * (8 + (if limit > 0: random.below(limit) else: 0))
  if random.isOneIn(3): random.below(100) else: min(random.below(20), random.below(20))

func completeTalent(player: var Player; age: int; origin: var Origin; random: var Random) =
  ## Make up how good he is now and can become. The level of where he comes from gets higher if he
  ## is a great talent.
  player.completePotential(origin, random)
  let shortfall = age.drawShortfall(origin, random)
  if player.ability notin talentLimits:
    player.ability = clamp(player.potential - shortfall, talentLimits.a, talentLimits.b)

func completeNerves(player: var Player; age: int; origin: Origin; random: var Random) =
  ## Make up how steady he is, which comes with age, and how he plays in the matches that matter,
  ## where every other player gets a new number even if one is known.
  if player.attributes[consistency] notin consistencyLimits:
    let worst = random.below(6) + 1
    let best = highestLevel - random.below(4)
    let usual = (2 * age - 24) div 3 + (10 * origin.level + origin.nation) div 20 - 10
    player.attributes[consistency] = clamp(usual + random.swing(5), worst, best)
  let isKept = random.isOneIn(2) and player.attributes[bigOccasion] in 1 .. 20
  if not isKept: player.attributes[bigOccasion] = random.below(20) + 1

# --- Missing facts ---
# Facts about a player that the database does not know, made up when a game begins: when he was
# born and where he plays.

const
  unknownYear = 1900
  youngestAge = 16
  youngestYear = 1981 ## for somebody who would be younger still
  sweeperLimit = 3 ## how well a defender can play behind the others is below this
  britishSweeperLimit = 2 ## where next to no team plays with a sweeper

func drawOther(others: Others; random: var Random): Profile =
  others.look(PlayerId(random.below(others.count)))

func completeBirth(player: var Player; today: Date; others: Others; random: var Random) =
  ## Make up what is missing of the date of birth, so that he is old enough. The year and the month
  ## are those of other players.
  template born: untyped = player.born
  while true:
    while born.year == unknownYear: born.year = others.drawOther(random).born.year
    while born.month == 0: born.month = others.drawOther(random).born.month
    if born.day == 0: born.day = random.below(monthDays(born.year, born.month)) + 1
    if player.age(today) >= youngestAge: return
    born = Date(year: youngestYear)

func drawFit(random: var Random): Fit = Fit(random.below(2) + 1)

func drawPlaces(player: var Player; places: openArray[Position]; least: int; random: var Random) =
  ## Draw how well he plays in each of these places. One of the main ones has to be his own, and all
  ## together have to be worth something.
  template fit(position: Position): untyped = player.positions[position]
  while true:
    var (sum, hasOwn) = (0, false)
    for place in places:
      fit(place) = if place == support: Fit(random.below(3)) else: random.drawFit
      sum += fit(place)
      if fit(place) == ownPlace and place notin {anchor, support}: hasOwn = true
    if sum >= least and hasOwn: return

func drawLines(player: var Player; random: var Random) =
  ## Somebody of whom nothing is known plays in goal or in some of the other lines.
  if random.isOneIn(8):
    player.positions[goalkeeper] = 1
    return
  while player.positions[defender] + player.positions[midfielder] + player.positions[attacker] == 0:
    for position in [defender, midfielder, attacker]:
      if random.isOneIn(3): player.positions[position] = 1

func settlePlaces(player: var Player; isBritish: bool; random: var Random) =
  ## Make some of the lines that he can play in his own, and draw the places between them.
  template fit(position: Position): untyped = player.positions[position]
  var lines: set[Position]
  for position in [defender, midfielder, attacker]:
    if fit(position) > ownPlace: return
    if fit(position) > 0: lines.incl position
  if lines == {defender}:
    let isLimited = isBritish and not random.isOneIn(30)
    fit(sweeper) = Fit(random.below(if isLimited: britishSweeperLimit else: sweeperLimit))
    fit(defender) = ownPlace
  elif lines == {defender, midfielder}: player.drawPlaces([defender, anchor, midfielder], 4, random)
  elif lines == {midfielder, attacker}:
    player.drawPlaces([midfielder, support, attacker], 4, random)
  elif lines == {defender, midfielder, attacker}:
    player.drawPlaces([defender, anchor, midfielder, support, attacker], 7, random)
  else:
    for position in lines: fit(position) = ownPlace

func completePositions(player: var Player; isBritish: bool; random: var Random) =
  ## Give him a place of his own, if he has none.
  template fit(position: Position): untyped = player.positions[position]
  if ownPlace in player.positions: return
  for between in [sweeper, anchor, support]: fit(between) = 0
  if fit(goalkeeper) + fit(defender) + fit(midfielder) + fit(attacker) == 0:
    player.drawLines(random)
  if fit(goalkeeper) == 1: fit(goalkeeper) = ownPlace else: player.settlePlaces(isBritish, random)

func drawSides(player: var Player; sides: openArray[Side]; least: int; random: var Random) =
  ## Draw how well he plays on each of these sides, until all together are worth enough.
  while true:
    var sum = 0
    for side in sides:
      player.sides[side] = random.drawFit
      sum += player.sides[side]
    if sum >= least: return

func completeSides(player: var Player; random: var Random) =
  ## Give him a side of his own, if he has none and does not keep goal.
  if player.positions[goalkeeper] != 0 or ownPlace in player.sides: return
  const inOrder = [leftSide, center, rightSide]
  var known: set[Side]
  while true:
    for side in inOrder:
      if player.sides[side] > ownPlace: return
      if player.sides[side] > 0: known.incl side
    if known != {}: break
    for side in inOrder:
      if random.isOneIn(3): player.sides[side] = 1
  if known == {leftSide, center}: player.drawSides([leftSide, center], 3, random)
  elif known == {center, rightSide}: player.drawSides([center, rightSide], 3, random)
  elif known == {leftSide, center, rightSide}: player.drawSides(inOrder, 4, random)
  else:
    for side in known: player.sides[side] = ownPlace

func fitPlacesTogether(player: var Player) =
  ## Whoever plays in two places also plays between them, and a sweeper plays in the middle.
  template fit(position: Position): untyped = player.positions[position]
  if fit(defender) == ownPlace and fit(midfielder) == ownPlace: fit(anchor) = ownPlace
  if fit(anchor) == ownPlace and fit(defender) < ownPlace and fit(midfielder) < ownPlace:
    fit(midfielder) = ownPlace
  if fit(sweeper) == ownPlace and player.sides[center] < ownPlace: player.sides[center] = ownPlace

# --- Completion ---
# All that the database does not know of a player, made up when a game begins, or when he comes to
# replace somebody who has retired.

func complete*(game: Game; id: PlayerId; others: Others; kept: set[Bug];
               random: var Random): Player =
  ## The player with everything known.
  result = game.players[id]
  let today = game.today.get
  result.completeBirth(today, others, random)
  result.completePositions(game.isBritish(result.nation.get), random)
  result.completeSides(random)
  result.fitPlacesTogether
  var origin = game.findOrigin(result, random)
  result.completeTalent(result.age(today), origin, random)
  result.completeNerves(result.age(today), origin, random)
  result.hasWorkPermit = true
  result.completeAttributes(id, others, isNewGame = game.isBeingSetUp, kept, random)
