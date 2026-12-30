## The health of players from day to day: how they get hurt, and how they heal.

import std/options
import ../[games, lists, players, random, teams]
import ../teams/squads
import ../transfers/market
import injuries, morale, profiles, reports

# --- Fitness ---
# What a day of rest, of training or of healing does to the body of a player.

const
  leastRested = 70
  mostTrained = 100
  leastInPreseason = 50
  readyForSeason = 95
  healingChances = 40
  setbackDays = 5
  dayOfRest = 500

func rest*(player: var Player; random: var Random) =
  ## Get less fit, by a day without training.
  player.fitness = max(player.fitness - 2 - random.below(2), leastRested)

func train*(player: var Player; random: var Random) =
  player.fitness = min(player.fitness + 2 + random.below(2), mostTrained)

func startPreseason(player: var Player; daysToMatch: Option[int]) =
  ## Begin the first training after the summer. There is less to do if the first match is near.
  player.fitness = if daysToMatch.isNone: leastRested
                   else: max(leastInPreseason, readyForSeason - daysToMatch.get)

func heal(player: var Player; random: var Random) =
  ## Let a day go by for somebody who is hurt. The determined are back earlier, and those who may
  ## never be back have setbacks. Only with a hurt head can he still train.
  if player.injury.bodyPart != head: player.rest(random)
  dec player.daysInjured
  if player.daysInjured != 0 and
      player.attributes[determination] > random.below(healingChances): dec player.daysInjured
  if player.endsCareer and (not random.isOneIn(5) or player.daysInjured == 0):
    player.daysInjured += random.below(setbackDays) + 1

func recover*(player: var Player; random: var Random) =
  ## Get over the last match.
  player.condition = min(player.condition + dayOfRest + random.below(100), mostCondition)

# --- Injuries ---
# How a player gets hurt, and what it does to him.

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
  drawnNumbers = 80 ## a few more than there are injuries
  oldestWithShinSplints = 24
  weights: array[Severity, int] = [8, 15, 55, 105] ## the greater, the rarer
  weakSpotShare = 5
  blows = [(360, -20), (180, -15), (90, -10), (30, -5), (0, -3)] ## to the morale, by the days
  searches = 100

func canHave(player: Player; injury: Injury; accident: Accident; age: int): bool =
  let part = injury.bodyPart
  let isKeeper = player.canKeepGoal
  part in areaParts[if isKeeper: upperHalf else: accident.area] and
    not (accident.isInMatch and part == wholeBody) and (isKeeper or part != hand) and
    (injury != shinSplints or age <= oldestWithShinSplints)

func drawPossible(player: Player; accident: Accident; age: int; random: var Random): Injury =
  ## Any injury that he can have now.
  result = noInjury
  while result == noInjury or not player.canHave(result, accident, age):
    result = Injury.numbered(random.below(drawnNumbers)).get(noInjury)

func drawInjury(player: Player; accident: Accident; age: int; random: var Random): Injury =
  ## The luckiest of many injuries: mostly a light one, or the one that he always gets.
  var least = high(int)
  result = noInjury
  for attempt in 1 .. attempts:
    let injury = player.drawPossible(accident, age, random)
    var weight = weights[injuryKinds[injury].severity]
    if injury == player.weakSpot: weight = max(2, weight div weakSpotShare)
    let luck = random.below(weight)
    if luck < least: (result, least) = (injury, luck)

func moraleBlow(days: int): int =
  for (least, blow) in blows:
    if days >= least: return blow
  0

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
  none(PlayerId)

func neverRecover(game: Game; id: PlayerId; player: var Player; others: Others;
                  random: var Random): Option[Exchange] =
  ## Let him never be as good again, and somebody else in his place, so that the game has as many
  ## good players as before.
  let successor = game.findSuccessor(id, player, others, random)
  result = none(Exchange)
  if successor.isSome:
    result = some(Exchange(player: successor.get, ability: player.ability))
    player.ability = others.look(successor.get).ability
  player.endsCareer = random.below(100) <= 25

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
    game.neverRecover(id, player, others, random)
  else: none(Exchange)

func passOn*(game: var Game; exchange: Option[Exchange]) =
  ## Let the other one, if there is one, become as good as the injured player was.
  if exchange.isSome: game.players[exchange.get.player].ability = exchange.get.ability

# --- Days ---
# A day for the health of a player: he trains, rests or heals, and may hurt himself. That can matter
# to others, and people are told of it.

type
  Plans = object
    ## The days until the next match of a player's team, or none if that is too far away.
    clubMatch: Option[int] ## only known of clubs that are followed
    countryMatch: Option[int] ## none if he has nothing to do with his national team
  HealthHelp* = object
    ## What the rules here have to ask others for.
    others*: Others
    countDaysToMatch*: proc (team: ClubId): Option[int] {.noSideEffect, gcsafe.}
    countDaysToSeason*: proc (club: ClubId): Option[int] {.noSideEffect, gcsafe.}
    isAwayWithCountry*: proc (player: PlayerId): bool {.noSideEffect, gcsafe.}
    findDuty*: proc (nation: ClubId): Option[Duty] {.noSideEffect, gcsafe.}
      ## none if his country has no match soon enough

const
  famous = 160 ## so well known that everybody hears of a long injury
  longForCountry = 7 ## days of an injury, for a national team
  mostDaysToMatch = 14 ## a team that plays so soon trains
  summer = 7 .. 8 ## the months in which nobody trains at clubs that are not followed
  carelessness = 5 ## added to how easily somebody gets hurt
  trainings = 5000 ## of so many, that is how many hurt a player
  keeperTrainings = 4000 ## more for each point that he is worth as a goalkeeper

func isSoon(days: Option[int]): bool = days.isSome and days.get <= mostDaysToMatch

func isWithCountry*(player: Player; nationalTeam: Club; id: PlayerId): bool =
  ## Has he to do with his national team this season?
  player.nationalSeason.games != 0 or nationalTeam.isInSquad(id)

func isTraining(game: Game; player: Player; plans: Plans): bool =
  ## Does he train today, with his club or for his country?
  if game.weekday == sunday: return false
  let isActive = if game.isPlayed(player.playsFor): plans.clubMatch.isSoon
                 else: game.today.get.month notin summer
  isActive or plans.countryMatch.isSoon

func readPlans(market: Market; id: PlayerId; help: HealthHelp): Plans =
  ## The search for a match takes long, so it is only for the teams that matter.
  template player: untyped = market.game.players[id]
  let (team, nation) = (player.playsFor, player.nation.get)
  result = Plans()
  if market[team].isPlayed: result.clubMatch = help.countDaysToMatch(team)
  if player.isWithCountry(market.club(nation), id):
    result.countryMatch = help.countDaysToMatch(nation)

func hurtsHimself(player: Player; random: var Random): bool =
  ## Does this day's training hurt somebody who is well?
  random.below(trainings + keeperTrainings * player.positions[goalkeeper]) <
    player.attributes[injuryProneness] + carelessness

func isHealing(player: Player; random: var Random): bool =
  ## Does this day help somebody who is hurt? If he is too badly hurt to go on, only every other one
  ## does.
  player.daysInjured != 0 and not (random.isOneIn(2) and player.endsCareer)

func isInfectious(player: Player): bool =
  player.daysInjured != 0 and player.injury.bodyPart == wholeBody

func catches(player, sick: Player; random: var Random): bool =
  ## Does a teammate catch what somebody has? Not if it is also what he had last.
  player.daysInjured == 0 and player.injury != sick.injury and random.isOneIn(50)

func injure(market: var Market; id: PlayerId; injury: Option[Injury]; others: Others;
            random: var Random) =
  ## Let something happen to a player outside of a match.
  let area = if random.isOneIn(2): lowerHalf else: upperHalf
  var player = market.player(id)
  let accident = Accident(area: area, injury: injury)
  let exchange = market.game.injure(id, player, accident, others, random)
  market.game.players[id] = player
  market.game.passOn(exchange)

func spreadIllness(market: var Market; id: PlayerId; help: HealthHelp; random: var Random) =
  ## Let those catch it who are with a player now.
  template sick: untyped = market.game.players[id]
  let team = if help.isAwayWithCountry(id): sick.nation.get else: sick.playsFor
  for other in market.club(team).squadPlayers:
    if market.player(other).catches(sick, random):
      market.injure(other, some(sick.injury), help.others, random)

func playerToTell(market: Market; id: PlayerId): Option[ClubId] =
  ## The team of a person who wants to know how a player is. His country comes first.
  template player: untyped = market.game.players[id]
  let nation = player.nation.get
  if market[nation].isLedByHuman and player.isWithCountry(market.club(nation), id): some(nation)
  else: market.clubToTell(player)

func isGreatLoss(market: Market; player: Player): bool =
  ## Do people hear of an injury though they have nothing to do with the player?
  const mostFame = 200
  let shortfall = mostFame - player.reputation
  player.reputation >= famous and market[player.club.get].isPlayed and
    player.daysInjured > max(100, shortfall * shortfall div 6)

func leaveCountry(market: var Market; id: PlayerId; report: var Report; isTold: bool;
                  help: HealthHelp) =
  ## Settle what an injury means for the national team that he is in. A person decides about it, but
  ## the computer sends him home, and `report` says so.
  template player: untyped = market.game.players[id]
  let nation = player.nation.get
  if not market.club(nation).isInSquad(id): return
  let duty = help.findDuty(nation)
  if duty.isNone: return
  let isDecidedByPerson = isTold and report.team == nation and market[nation].isLedByHuman
  if not isDecidedByPerson:
    if player.daysInjured <= longForCountry: return
    report.isWithdrawn = true
    if duty.get.canReplace:
      market.game.clubs[nation].withdraw(id, takesShirt = isTold and
                                                         market[report.team].isLedByHuman)
      market.game.players[id].callUp = sentHomeInjured
  report.duty = duty

func tellAboutInjury(market: var Market; id: PlayerId; help: HealthHelp): Outcome =
  ## The doctors have found out what he has.
  template player: untyped = market.game.players[id]
  let (club, nation) = (player.club.get, player.nation.get)
  var told = market.playerToTell(id)
  if (told.isNone or told != some(nation) and not market[club].isLedByHuman) and
      market.isGreatLoss(player): told = some(club)
  var report = Report(kind: injured, player: id, team: told.get(club))
  market.leaveCountry(id, report, told.isSome, help)
  player.isInjuryKnown = true
  if not market[club].isLedByHuman and player.transferStatus == forLoan and not player.isOnLoan:
    player.transferStatus = undecided
  if told.isNone: return
  let isMissed = player.callUp == inNationalTeam or player.nationalSeason.games != 0
  if not market[report.team].isLedByHuman and market[nation].isPlayed and isMissed:
    report.team = nation
    report.isForCountry = true
  result.report = some(report)

func getBetter(market: var Market; id: PlayerId; isTraining: bool; help: HealthHelp;
               random: var Random): Outcome =
  template player: untyped = market.game.players[id]
  player.heal(random)
  result = Outcome()
  if player.daysInjured == 0:
    let told = market.playerToTell(id)
    if told.isSome: return recovered.reports(id, told.get)
  elif player.isInfectious and isTraining: market.spreadIllness(id, help, random)

func passHealthDay*(market: var Market; id: PlayerId; help: HealthHelp;
                    random: var Random): Outcome =
  ## Let him train, rest or heal, and perhaps hurt himself.
  template player: untyped = market.game.players[id]
  let isTraining = market.game.isTraining(player, market.readPlans(id, help))
  if isTraining and player.daysInjured == 0 and player.hurtsHimself(random):
    market.injure(id, none(Injury), help.others, random)
  result = Outcome()
  if player.daysInjured != 0 and not player.isInjuryKnown:
    return market.tellAboutInjury(id, help)
  if player.isHealing(random): return market.getBetter(id, isTraining, help, random)
  if market.today.isOn(seasonStart):
    player.startPreseason(help.countDaysToSeason(player.club.get))
  elif isTraining: player.train(random)
  else: player.rest(random)
