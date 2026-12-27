## How good a player is of whom the database does not know it, made up when a game begins. It
## depends on how good his club and his country are, on his age, and on luck.

import games, random, teams

type Origin* = object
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

func isBritish*(game: Game; nation: ClubId): bool =
  ## Is it a country of the British Isles?
  nation in game.leagues[england].nations or nation in game.leagues[scotland].nations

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

func completeTalent*(player: var Player; age: int; origin: var Origin; random: var Random) =
  ## Make up how good he is now and can become. The level of where he comes from gets higher if he
  ## is a great talent.
  player.completePotential(origin, random)
  let shortfall = age.drawShortfall(origin, random)
  if player.ability notin talentLimits:
    player.ability = clamp(player.potential - shortfall, talentLimits.a, talentLimits.b)

func completeNerves*(player: var Player; age: int; origin: Origin; random: var Random) =
  ## Make up how steady he is, which comes with age, and how he plays in the matches that matter,
  ## where every other player gets a new number even if one is known.
  if player.attributes[consistency] notin consistencyLimits:
    let worst = random.below(6) + 1
    let best = highestLevel - random.below(4)
    let usual = (2 * age - 24) div 3 + (10 * origin.level + origin.nation) div 20 - 10
    player.attributes[consistency] = clamp(usual + random.swing(5), worst, best)
  let isKept = random.isOneIn(2) and player.attributes[bigOccasion] in 1 .. 20
  if not isKept: player.attributes[bigOccasion] = random.below(20) + 1
