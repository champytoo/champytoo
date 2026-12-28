## How well a player suits a place in a team, for the match that it has today.
##
## The places are explained in `formations.nim`. How good a player is comes from what is known of
## him, so his reputation counts, and never his ability itself. 200 is about the best that there is.

import std/options
import ../[games, teams]
import ../matches/matches
import formations

type
  Place* = range[goalPlace .. lastPlace]
  Line* = range[0 .. 6] ## the goal and the six lines of the pitch
  Spot* = object
    ## What a player is wanted for.
    place*, run*: Place ## where he runs to from there; the same if he stays
    isOnBench*: bool ## as a substitute for it
  Occasion* = object
    ## What there is to know about today for a team, to rate its players.
    isNational*, hasMatch*, isFriendly*: bool
    isFirstSeason*: bool ## when the game knows little of a player's form yet
    isBeingSetUp*: bool ## then nobody is hurt or tired
    importance*: int
    minute*: int ## of the match, if it is on
  Judgement = object
    ## What there is to say of a player on an occasion, wherever he plays.
    level: int ## how good he is taken to be
    health: int ## what tiredness and a short injury take from a rating, as a number below 0
    running: int ## what he gains by running to another place
    isLost: bool ## for long, by an injury
    isUnknown: bool
    appearance: Option[Appearance] ## what he did so far in the match that is on
  Rating = object
    staying, running: int ## if he stays at the place, and if he runs to another from there
  Ratings* = object
    ## All that there is to say of a player on an occasion.
    inTeam: array[Place, Rating]
    onBench: array[Line, Rating] ## for a substitute the side of the pitch does not matter

const
  linePositions: array[1 .. 6, Position] = [sweeper, defender, anchor, midfielder,
                                             support, attacker] ## from the own goal on
  trueGoalkeeper = 2
  (lineWorth, sideWorth, mostForSide) = (60, 40, 80) ## points for a skill of 1
  goalWorth = 120
  leastFit = 160 ## points, of 200
  never = -1000
  scale = 200
  greatMatch = 15 ## importance; below it there is room for the young
  fewGames = 10
  usualMorale* = 10
  usualRunning = 30 ## what three average skills give for a run to another place
  settlingTime = 60 ## minutes: only then does his play today count in full
  percent = 100
  earlyGoalkeeperShare = 5
  unknownPlayerCost = 100
  longInjury = 15 ## days
  injured = -250

func findOccasion*(game: Game; match: Match; id: ClubId; side: MatchSide): Occasion =
  ## Today, for a team that is a side of the match.
  Occasion(isNational: game.isNational(id), hasMatch: game.clubs[id].matchPhase != noMatch,
           isFriendly: match.competition.isSome and match.competition.get in game.friendlies,
           isFirstSeason: game.seasonsBegun <= 1, isBeingSetUp: game.isBeingSetUp,
           importance: match.teams[side].importance, minute: match.minute)

func rateHalfSide(side, center: Fit): int =
  ## Points for a place between the side and the center.
  min(mostForSide, side * sideWorth div 2 + center * sideWorth)

func rateSide(player: Player; place: Place): int =
  ## Points for the side of the pitch.
  case range[0 .. lineWidth - 1]((place - 1) mod lineWidth)
  of 0: player.sides[leftSide] * sideWorth
  of 1: rateHalfSide(player.sides[leftSide], player.sides[center])
  of 2: player.sides[center] * sideWorth
  of 3: rateHalfSide(player.sides[rightSide], player.sides[center])
  of 4: player.sides[rightSide] * sideWorth

func lineOf*(place: Place): Line = (place + lineWidth - 1) div lineWidth

func rateLine(player: Player; line: Line): int =
  ## Points for the line that a place is in.
  if line == 0: (if player.positions[goalkeeper] > 0: goalWorth else: never)
  elif player.positions[goalkeeper] == trueGoalkeeper: never
  else: lineWorth * player.positions[linePositions[line]]

func rateColumn(player: Player; place: Place; forLine: int): int =
  ## Points for the side of the pitch, if the line has these.
  if forLine == never: never
  elif place == goalPlace: mostForSide
  else: player.rateSide(place)

func rateSkill*(player: Player; place: Place): int =
  ## Only his skill at a place, however good he is: up to 260, and below 0 if he cannot play there.
  let forLine = player.rateLine(lineOf(place))
  forLine + player.rateColumn(place, forLine)

func mix(one, other, share, whole: int): int =
  ## Something between two numbers: `share` parts of `whole` of the first.
  (one * share + other * (whole - share)) div whole

func addForm*(reputation, form: int): int =
  ## How good someone with this reputation is taken to be while he plays like this.
  (2 * form + 3 * reputation) div 4

func ratePlayer(occasion: Occasion; player: Player): int =
  ## How good he is taken to be, whatever his place.
  let known =
    if occasion.isNational:
      if occasion.hasMatch and occasion.isFriendly: player.reputation
      else: addForm(player.reputation, player.nationalForm)
    elif occasion.hasMatch and occasion.importance < greatMatch:
      mix(player.reputation, player.potential, occasion.importance, mostImportance)
    elif occasion.isFirstSeason and player.domesticSeason.games < fewGames:
      mix(player.reputation, player.usualLevel, 1, 2)
    else: addForm(player.reputation, player.form)
  known + player.morale - usualMorale

func combine(judgement: Judgement; points: int; isGoal: bool; minute: int): int =
  ## One number from the points for the place and from how good he is. In a match also from how he
  ## plays today, or for a substitute from how much of it is over.
  if points < 0: return points + judgement.level
  if judgement.appearance.isSome:
    let today = judgement.appearance.get
    if today.isOnPitch:
      let share = min(settlingTime, minute - today.minuteOn)
      return points * mix(max(0, today.level), judgement.level, share, percent) div scale
    if today.status == onBench:
      let value = points * (judgement.level * min(settlingTime, minute) div percent) div scale
      return if isGoal: value div earlyGoalkeeperShare else: value
  points * judgement.level div scale

func injuryCost(days: int): int =
  ## What a short injury takes from a rating.
  case days
  of 1 .. 3: 10
  of 4 .. 7: 40
  of 8 .. longInjury - 1: 70
  else: 0

func countTiredness(player: Player): int =
  ## What tiredness takes from a rating, as a number below 0.
  (player.fitness - percent) div 2 + (player.condition div percent - percent) div 2

func judge(player: Player; occasion: Occasion; appearance: Option[Appearance]): Judgement =
  let isTested = not occasion.isBeingSetUp
  Judgement(level: occasion.ratePlayer(player), appearance: appearance,
            isLost: isTested and player.daysInjured >= longInjury,
            isUnknown: player.isMadeUp and player.positions[goalkeeper] == 0,
            health: (if isTested: player.countTiredness - player.daysInjured.injuryCost else: 0),
            running: player.attributes[stamina] + player.attributes[positioning] +
              player.attributes[offTheBall] - usualRunning)

func fitsPlace*(player: Player; place: Place): bool =
  ## Is the place, or one much like it, his own?
  let forLine = player.rateLine(lineOf(place))
  forLine + player.rateColumn(place, forLine) >= leastFit

func toRating(judgement: Judgement; points: int; isGoal: bool; minute: int): Rating =
  ## What the points for a place are worth from this player.
  if judgement.isLost: result.staying = injured
  elif points != 0:
    result.staying = judgement.combine(points, isGoal, minute)
    if judgement.isUnknown and not isGoal: result.staying -= unknownPlayerCost
    result.running = judgement.running
  result.staying += judgement.health
  result.running += result.staying

func rate*(player: Player; occasion: Occasion; appearance: Option[Appearance]): Ratings =
  ## How well a player suits each place. `appearance` is what he did so far in the match that is on.
  let judgement = player.judge(occasion, appearance)
  result = Ratings()
  for line, rating in result.onBench.mpairs:
    rating = judgement.toRating(player.rateLine(line) * 5 div 3, line == 0, occasion.minute)
  for place, rating in result.inTeam.mpairs:
    rating = judgement.toRating(player.rateSkill(place), place == goalPlace, occasion.minute)

func at*(ratings: Ratings; spot: Spot): int =
  ## How well he suits what he is wanted for.
  let rating = if spot.isOnBench: ratings.onBench[lineOf(spot.place)]
               else: ratings.inTeam[spot.place]
  if spot.run == spot.place: rating.staying else: rating.running

func rateInMatch*(player: Player; place: Place; level: int): int =
  ## How well he plays at a place in a match, if his level is this today. The place takes something
  ## from it unless it is his own.
  let forLine = player.rateLine(lineOf(place))
  let suited = level - percent + forLine div 2 + player.rateColumn(place, forLine) div 2
  (if player.daysInjured >= longInjury: injured else: suited - player.daysInjured.injuryCost) +
    (player.fitness - percent) div 2
