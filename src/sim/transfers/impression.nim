## How good a player seems to clubs that would buy him.
##
## They see his reputation and what he may become, how he played this season, and his skills as far
## as these matter where he plays.

import ../games
import ../players/skills

type
  Misjudgement* = enum
    ## What the original does wrongly here, if it is to stay.
    noPrime ## it leaves out the age of players in their best years
    skippedSkills ## and each skill that can do as much harm as good, such as stamina
  Effect = tuple
    ## What an attribute takes from a player who has none of it, and gives to one who has all, for
    ## each point that he is worth at a position.
    worst, best: int
  Demand = object
    attribute: Attribute
    effects: array[Position, Effect]

const
  most = 200
  worst = 1
  mostSteadiness = 20
  enoughGames = 20 ## to judge him by this season alone
  seasonEnd = (month: 6, day: 16) ## of the month that follows it
  keeperYears = 2 ## that goalkeepers last longer
  grownUp = 29
  mostBonus = 35 ## for his skills
  mostDoubt = 20 ## how far he can be from his reputation

func misjudge*(forgetsPrime, ignoresSkills: bool): set[Misjudgement] =
  ## Those that are to stay.
  result = {}
  if forgetsPrime: result.incl noPrime
  if ignoresSkills: result.incl skippedSkills

func demand(attribute: Attribute; keeper, back, middle, front: Effect): Demand =
  Demand(attribute: attribute, effects: [goalkeeper: keeper, sweeper: (0, 0), defender: back,
         anchor: (0, 0), midfielder: middle, support: (0, 0), attacker: front])

const demands = [
  demand(passing, (-2, 6), (-2, 6), (-10, 10), (-2, 6)),
  demand(tackling, (-10, 0), (-10, 0), (-10, 10), (-2, 6)),
  demand(heading, (-2, 2), (-2, 0), (0, 0), (0, 4)),
  demand(stamina, (0, 0), (-10, 10), (-10, 10), (-10, 10)),
  demand(shooting, (0, 0), (0, 6), (-4, 10), (-10, 4)),
  demand(creativity, (0, 0), (0, 6), (-10, 10), (-4, 10)),
  demand(flair, (0, 0), (0, 6), (0, 8), (0, 10)),
  demand(dribbling, (0, 0), (0, 2), (0, 6), (-4, 10)),
  demand(pace, (0, 2), (-10, 10), (-4, 4), (-10, 10)),
  demand(positioning, (-4, 2), (-10, 0), (-6, 6), (0, 4))]

func extraYears(player: Player): int = (if player.isGoalkeeper: keeperYears else: 0)

func growthAtAge(player: Player; age: int; misjudged: set[Misjudgement]): int =
  ## How much better known he gets in a year. The original forgot to say so of those in their best
  ## years, for whom it took any number that was still in its memory.
  const (young, stillYoung, primeEnd, old, veryOld, perYear) = (15, 26, 29, 31, 33, 5)
  let years = age - player.extraYears
  if years >= veryOld: -20
  elif years >= old: -10
  elif age <= stillYoung: young
  elif noPrime in misjudged: 0
  else: min(young, perYear * (primeEnd - years))

func expectedGrowth(game: Game; player: Player; age: int; misjudged: set[Misjudgement]): int =
  ## How much better known he will be by the end of the season.
  let growth = player.growthAtAge(age, misjudged)
  let today = game.today.get
  if today.month == seasonEnd.month or
      today.month == seasonEnd.month + 1 and today.day < seasonEnd.day: return growth
  let months = today.monthsUntil(Date(year: game.season + 1, month: seasonEnd.month, day: 1))
  (12 - months) * growth div 12

func steadiness(game: Game; player: Player; age: int): int =
  ## How much of what he can do he seems to show each time, from 1 to 20: by his nature, and the
  ## more he has played by how well.
  const old = 30
  template has(attribute: Attribute): int = player.attributes[attribute]
  let season = player.domesticSeason + player.europeanSeason
  let rating = season.averageRating.get(game.usualRating)
  let form = clamp((rating - game.usualRating) * 6 div 100 + 10, 1, mostSteadiness)
  let shown = (2 * form + has(influence)) div 3
  let nature = (3 * has(influence) + 2 * has(consistency) + has(determination) +
                has(bigOccasion)) div 7
  result = if season.games >= enoughGames: shown
           else: (shown * season.games + nature * (enoughGames - season.games)) div enoughGames
  let years = age - player.extraYears
  if years >= old: result -= 5 * (years - old + 1)
  result = clamp(result, 1, mostSteadiness)

func effect(player: Player; demand: Demand): Effect =
  ## What an attribute can do to him, by the position where it does most.
  result = (worst: 0, best: 0)
  for position in [goalkeeper, defender, midfielder, attacker]:
    let fit = player.positions[position]
    var effect = demand.effects[position]
    if demand.attribute == heading and position == defender and player.sides[center] == 2:
      effect.worst = -10
    result.worst = min(result.worst, effect.worst * fit)
    result.best = max(result.best, effect.best * fit)

func bonus(player: Player; age: int; misjudged: set[Misjudgement]): int =
  ## What his skills, his character and the number of his places add.
  const (weight, leastPlaces) = (24, 40)
  for demand in demands:
    let (worst, best) = player.effect(demand)
    if skippedSkills in misjudged and best + worst == 0: continue
    let skill = if demand.attribute == pace: player.skill(pace, age)
                else: player.attributes[demand.attribute]
    result += skill * (best - worst) div mostSteadiness + worst
  result += player.attributes[determination] * weight div mostSteadiness +
            (21 - player.attributes[injuryProneness]) * weight div mostSteadiness - weight
  var places = int(player.positions[goalkeeper]) # which counts twice
  for fit in player.positions: places += fit
  for fit in player.sides: places += fit
  clamp((result + (10 * places - leastPlaces) div 6) div 2, -mostBonus, mostBonus)

func seemingLevel*(game: Game; player: Player; misjudged: set[Misjudgement] = {}): int =
  ## How good he seems, from 1 to 200. The younger he is, the more counts what he may become.
  let age = player.age(game.today.get)
  let known = min(player.reputation + game.expectedGrowth(player, age, misjudged), most)
  let promise = if age < grownUp: 5 * (grownUp - age) else: 0
  let best = (known * (100 - promise) + player.potential * promise) div 100
  let steadiness = game.steadiness(player, age)
  let usual = (best * steadiness + best.onBadDay * (mostSteadiness - steadiness)) div mostSteadiness
  let level = min(usual + player.bonus(age, misjudged), player.reputation + mostDoubt)
  clamp(max(level, player.reputation - mostDoubt), worst, most)
