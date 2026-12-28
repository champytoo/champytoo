## A day for the health of a player: he trains, rests or heals, and may hurt himself.

import ../[games, players, random, teams]
import ../teams/squads
import injuries

type
  Plans* = object
    ## The days until the next match of a player's team, or none if that is too far away.
    clubMatch*: Option[int] ## only known of clubs that are followed
    countryMatch*: Option[int] ## none if he has nothing to do with his national team

const
  mostDaysToMatch = 14 ## a team that plays so soon trains
  summer = 7 .. 8 ## the months in which nobody trains at clubs that are not followed
  carelessness = 5 ## added to how easily somebody gets hurt
  trainings = 5000 ## of so many, that is how many hurt a player
  keeperTrainings = 4000 ## more for each point that he is worth as a goalkeeper
  leastRested = 70
  mostTrained = 100
  leastInPreseason = 50
  readyForSeason = 95
  healingChances = 40
  setbackDays = 5
  dayOfRest = 500
  bestCondition = 10000

func isSoon(days: Option[int]): bool = days.isSome and days.get <= mostDaysToMatch

func isWithCountry*(player: Player; nationalTeam: Club; id: PlayerId): bool =
  ## Has he to do with his national team this season?
  player.nationalSeason.games != 0 or nationalTeam.isInSquad(id)

func isTraining*(game: Game; player: Player; plans: Plans): bool =
  ## Does he train today, with his club or for his country?
  if game.weekday == sunday: return false
  let isActive = if game.isPlayed(player.playsFor): plans.clubMatch.isSoon
                 else: game.today.get.month notin summer
  isActive or plans.countryMatch.isSoon

func hurtsHimself*(player: Player; random: var Random): bool =
  ## Does this day's training hurt somebody who is well?
  random.below(trainings + keeperTrainings * player.positions[goalkeeper]) <
    player.attributes[injuryProneness] + carelessness

func isHealing*(player: Player; random: var Random): bool =
  ## Does this day help somebody who is hurt? If he is too badly hurt to go on, only every other one
  ## does.
  player.daysInjured != 0 and not (random.isOneIn(2) and player.endsCareer)

func rest*(player: var Player; random: var Random) =
  ## Get less fit, by a day without training.
  player.fitness = max(player.fitness - 2 - random.below(2), leastRested)

func train*(player: var Player; random: var Random) =
  player.fitness = min(player.fitness + 2 + random.below(2), mostTrained)

func startPreseason*(player: var Player; daysToMatch: Option[int]) =
  ## Begin the first training after the summer. There is less to do if the first match is near.
  player.fitness = if daysToMatch.isNone: leastRested
                   else: max(leastInPreseason, readyForSeason - daysToMatch.get)

func heal*(player: var Player; random: var Random) =
  ## Let a day go by for somebody who is hurt. The determined are back earlier, and those who may
  ## never be back have setbacks. Only with a hurt head can he still train.
  if player.injury.bodyPart != head: player.rest(random)
  dec player.daysInjured
  if player.daysInjured != 0 and
      player.attributes[determination] > random.below(healingChances): dec player.daysInjured
  if player.endsCareer and (not random.isOneIn(5) or player.daysInjured == 0):
    player.daysInjured += random.below(setbackDays) + 1

func isInfectious*(player: Player): bool =
  player.daysInjured != 0 and player.injury.bodyPart == wholeBody

func catches*(player, sick: Player; random: var Random): bool =
  ## Does a teammate catch what somebody has? Not if it is also what he had last.
  player.daysInjured == 0 and player.injury != sick.injury and random.isOneIn(50)

func recover*(player: var Player; random: var Random) =
  ## Get over the last match.
  player.condition = min(player.condition + dayOfRest + random.below(100), bestCondition)
