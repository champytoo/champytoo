## What a player is like when he comes into the game, apart from what he can do: how well known he
## is, whom he plays well with, whether he is hurt, and how he played lately.

import std/options
import ../[games, random, teams]
import ../matches/injuring
import ../players/[habits, injuries, skills]
import ../teams/[formations, suitability]
import ../transfers/impression
import profiles
export impression.Misjudgement, impression.misjudge

type KnownPatient = tuple
  name: string
  injury: Injury
  days: tuple[least, spread: int]
  careerRisk, weakSpotRisk: int ## it happens once in so many times; never for 0

type Beginning* = object
  ## What else happens when a player comes into the game.
  habits*: Habits
  exchange*: Option[Exchange] ## of what he can do, with somebody else
  wayOut*: Option[ClubId] ## where he belongs if he has no club

const
  numbers = 256
  fame = 1 .. 200 ## how well known a player can be
  mostStandard = 20 ## of a country's leagues
  usualFitness = 70
  fullCondition = 10000
  usualMorale = 10
  (youngAge, oldAge) = (22, 30)
  patients: seq[KnownPatient] = @[ ## who was really hurt in July 1997
    ("Alan Shearer", tornAnkleLigaments, (180, 130), 0, 0),
    ("Andy Hinchcliffe", groinStrain, (50, 15), 0, 0),
    ("Joe Parkinson", damagedKneeCartilage, (244, 200), 2, 5),
    ("Tony Grant", tornAnkleLigaments, (100, 35), 30, 5),
    ("Andy Cole", groinStrain, (50, 15), 0, 0),
    ("Ole Gunnar Solskjaer", tornHamstring, (60, 30), 0, 0),
    ("Michael Duberry", damagedCruciateLigament, (50, 20), 0, 0),
    ("Robbie Fowler", damagedAchillesTendon, (55, 25), 0, 0),
    ("Oyvind Leonhardsen", tornHamstring, (55, 30), 0, 0),
    ("Jamie Redknapp", brokenAnkle, (60, 60), 0, 25),
    ("Tony Adams", slippedDisc, (55, 20), 15, 10),
    ("Darren Anderton", tornHamstring, (60, 250), 20, 2),
    ("Chris Armstrong", brokenAnkle, (50, 85), 0, 10),
    ("Celestine Babayaro", brokenShin, (120, 100), 0, 0),
    ("Julian Dicks", damagedCruciateLigament, (100, 250), 3, 25),
    ("Lee Sharpe", damagedCruciateLigament, (250, 150), 20, 40),
    ("Matthew Le Tissier", brokenArm, (60, 30), 0, 0),
    ("Gary Mabbutt", brokenShin, (50, 20), 0, 0),
    ("Tim Flowers", slippedDisc, (40, 10), 0, 0),
    ("Bernard Lambourde", tornKneeLigaments, (60, 60), 0, 0)]

func beginLevels*(game: Game; player: var Player; isNewcomer: bool; random: var Random) =
  ## Draw the numbers that are his own, and find out what he mostly shows of his ability. If his
  ## reputation is not known, it is worked out from that and from the leagues that he plays in. One
  ## who comes later is taken for what he can become, but half of it.
  player.aging = random.below(numbers)
  player.schedule = random.below(numbers)
  let steadiness = player.attributes[consistency]
  let best = if isNewcomer: player.potential else: player.ability
  let onGoodDays = if isNewcomer: best * steadiness div 2 else: best * steadiness
  let onBadDays = best.onBadDay * (20 - steadiness)
  player.usualLevel = (onGoodDays + onBadDays) div 20
  if player.reputation in fame: return
  let hasClub = player.club.get notin game.standIns
  let country = if hasClub: game.clubs[player.club.get].nation.get else: player.nation.get
  let known = player.usualLevel div (if hasClub: 2 else: 4) + random.below(50)
  player.reputation = known * game.clubs[country].leagueStandard div mostStandard

func drawAdaptation(game: Game; nation: ClubId; isNewcomer: bool; random: var Random): int =
  ## What he is used to. Mostly it is near the personality of his country, the more so the more its
  ## people play alike.
  result = random.below(personalities)
  if isNewcomer or not game.isReal(nation) or random.isOneIn(5): return
  let distance = random.upTo((5080 - 235 * game.clubs[nation].blend) div 19)
  result = (game.clubs[nation].personality + distance) mod personalities

func beginCondition*(game: Game; player: var Player; isNewcomer: bool; random: var Random) =
  ## Draw how well he plays with others. His body is what it is in every summer.
  player.clubAdaptation = game.drawAdaptation(player.nation.get, isNewcomer, random)
  player.nationalAdaptation = game.drawAdaptation(player.nation.get, isNewcomer, random)
  player.fitness = usualFitness
  player.condition = fullCondition

func hurt(game: Game; id: PlayerId; player: var Player; patient: KnownPatient; others: Others;
          random: var Random): Option[Exchange] =
  ## Let somebody have the injury that he really had.
  let accident = Accident(area: upperHalf, injury: some(patient.injury), days: some(patient.days))
  result = game.injure(id, player, accident, others, random)
  if patient.careerRisk > 0 and random.isOneIn(patient.careerRisk): player.endsCareer = true
  if patient.weakSpotRisk > 0 and random.isOneIn(patient.weakSpotRisk):
    player.weakSpot = patient.injury

func beginHealth*(game: Game; id: PlayerId; player: var Player; others: Others;
                  random: var Random): Option[Exchange] =
  ## Let a few be hurt already: those who really were, and some more by chance.
  result = none(Exchange)
  if game.seasonsBegun == 1:
    for patient in patients:
      if patient.name == player.firstName & " " & player.secondName:
        result = game.hurt(id, player, patient, others, random)
        player.isInjuryKnown = true
  if player.isInjuryKnown: return
  let luck = random.below(200 * player.positions[goalkeeper] + 155)
  if luck < player.attributes[injuryProneness] + 4:
    let area = if random.isOneIn(2): lowerHalf else: upperHalf
    result = game.injure(id, player, Accident(area: area), others, random)
    player.isInjuryKnown = true

func rateForCountry(game: Game; player: Player): int =
  ## How well he would have played for his country, if anybody had asked.
  let age = player.age(game.today.get)
  let forAge = if age < youngAge: (age - youngAge) div 2 else: min(0, oldAge - age)
  template country: untyped = game.clubs[player.nation.get]
  let promise = country.standing * player.reputation div 100 - 240
  let experience = min(20, max(player.caps, max(0, promise)))
  max(1, forAge + experience * 3 div 20 + player.reputation div 20 - 1)

func beginForm*(game: Game; player: var Player; random: var Random): Habits =
  ## Make up how he played in his last matches, and let the last place that suits him be the one
  ## where he always did.
  player.morale = usualMorale + random.swing(5)
  let national = game.rateForCountry(player)
  result = Habits()
  for match in 1 .. ratingCount:
    result.noteRating(player, forClub, if random.isOneIn(6): 6 else: 7)
    result.noteRating(player, forCountry, national)
  for place in goalPlace .. lastPlace:
    if player.fitsPlace(place): result.settleIn(place)

func findWayOut*(game: Game; player: Player): Option[ClubId] =
  ## Where he belongs, if he is without a club: some of these are too young to look for one.
  let club = player.club
  if club == game.freeTransfer or club == game.schoolboy: club
  elif club != game.retired: none(ClubId)
  elif player.age(game.today.get) < 19: game.schoolboy
  else: game.freeTransfer

func begin*(game: Game; id: PlayerId; player: var Player; others: Others;
            isNewcomer: bool; misjudged: set[Misjudgement]; random: var Random): Beginning =
  ## Make up what a player is like who comes into the game. What is `misjudged` stays wrong.
  game.beginLevels(player, isNewcomer, random)
  player.level = game.seemingLevel(player, misjudged)
  game.beginCondition(player, isNewcomer, random)
  result.exchange = game.beginHealth(id, player, others, random)
  result.habits = game.beginForm(player, random)
  result.wayOut = game.findWayOut(player)
