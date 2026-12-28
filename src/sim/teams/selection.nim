## The computer chooses a team: the formation, who plays where, and the bench.
##
## Each formation that the manager may use is filled with the players who suit it best, and the one
## with the best team is taken. How well a player suits a place is in `suitability.nim`.

import std/options
import ../[games, random]
import ../matches/matches
import duties, lineups, squad_places, suitability

type
  Wish* = enum
    ## What a team may want from the match.
    defendAllOut, defend, play, attack, attackAllOut
  Order* = object
    ## Whose team to choose, and what for.
    club*: ClubId
    side*: MatchSide
    wish*: Wish
    isDuringMatch*: bool ## to change the team, not to begin with it
  Tendency = object
    ## What a wish means for the choice.
    formations: Slice[int] ## that suit it
    defending, midfieldPlay, attacking: int ## what each is worth
    habit: int ## what the manager's usual formation is worth, in percent
  Limits = object
    ## What the match allows a team.
    bench: Slice[int] ## the shirts of its substitutes
    foreigners, substitutionsLeft, sentOff: int
  Weights = array[Place, int] ## how much each place counts for a team

const
  usualFormations = 6 .. 14
  mostDefensiveFormation = 0
  habitKinds = 3 ## a club is open to every third of the unusual formations
  usualStyles = 1 .. 3
  goalWeight = 1000
  tendencies: array[Wish, Tendency] = [
    Tendency(formations: 0 .. 0, defending: 6, midfieldPlay: 2, attacking: 1, habit: 105),
    Tendency(formations: 1 .. 5, defending: 4, midfieldPlay: 4, attacking: 1, habit: 105),
    Tendency(formations: 6 .. 14, defending: 3, midfieldPlay: 3, attacking: 3, habit: 115),
    Tendency(formations: 13 .. 15, defending: 1, midfieldPlay: 4, attacking: 4, habit: 105),
    Tendency(formations: 15 .. 18, defending: 1, midfieldPlay: 2, attacking: 6, habit: 105)]
  # What each line of the pitch does for defending, midfield play and attacking.
  lineShares = [(50, 25, 15), (40, 40, 9), (20, 28, 28), (10, 15, 20), (0, 1, 10), (0, 0, 1)]

func weigh(tendency: Tendency): Weights =
  ## How much each place counts for a team that wants this.
  result[goalPlace] = goalWeight
  for place in goalPlace + 1 .. lastPlace:
    let (defense, midfield, attack) = lineShares[(place - 1) div lineWidth]
    result[place] = defense * tendency.defending + midfield * tendency.midfieldPlay +
        attack * tendency.attacking

func findLimits(game: Game; match: Match; side: MatchSide): Limits =
  ## What the match of today allows.
  let competition {.cursor.} = game.competitions[match.competition.get]
  let team {.cursor.} = match.teams[side]
  Limits(bench: firstEleven.b + 1 .. firstEleven.b + competition.substitutes,
         foreigners: competition.foreigners, sentOff: team.sentOffCount,
         substitutionsLeft: competition.mostSubstitutions - team.substitutions)

func limitSubstitutions(places: var SquadPlaces; allowed: int) =
  ## Take back those who would come on if there are not so many substitutions left.
  for _ in allowed + 1 .. places.count(firstEleven, places.onBench):
    let exchange = places.findExchange(firstEleven, places.onBench, places.onPitch)
    places.wearers[exchange.shirt.get] = exchange.coming

func keepSubstitutes(places: var SquadPlaces) =
  ## Whoever has come on stays on: he gets the shirt where he does best against its wearer.
  for member in places.cameOn - places.wearing:
    var best = none(int)
    var highestGain = low(int)
    for shirt in firstEleven:
      let wearer = places.wearers[shirt]
      let spot = places.spotOf(shirt)
      if wearer.isSome and wearer.get notin places.cameOn:
        let gain = places.rateAt(member, spot) - places.rateAt(wearer.get, spot)
        if gain > highestGain:
          highestGain = gain
          best = some(int(shirt))
    if best.isSome: places.wearers[best.get] = some(member)

func leaveOutSentOff(places: var SquadPlaces; sentOff: int) =
  ## Play with one fewer for each red card, but never without a goalkeeper.
  for _ in lineupSize - sentOff + 1 .. places.count(firstEleven, places.everybody):
    let worst = places.findWorst(outOfGoal = true)
    if worst.isSome: places.wearers[worst.get] = none(Member)

func putSomeoneInGoal(places: var SquadPlaces) =
  ## If nobody is in goal, whoever is missed least goes there.
  if places.wearers[goalkeeperShirt].isSome: return
  let worst = places.findWorst(outOfGoal = false)
  if worst.isSome: swap(places.wearers[worst.get], places.wearers[goalkeeperShirt])

func limitForeigners(places: var SquadPlaces; bench: Slice[int]; allowed: int) =
  ## Exchange foreigners until there are no more than the competition allows, on the bench first.
  let locals = places.everybody - places.foreigners
  for _ in allowed + 1 .. places.count(1 .. bench.b, places.foreigners):
    var exchange = places.findExchange(bench, places.foreigners, locals)
    if exchange.coming.isNone:
      let other = places.findExchange(firstEleven, places.foreigners, locals)
      if other.shirt.isSome: exchange = other
    places.wearers[exchange.shirt.get] = exchange.coming

func fill(places: var SquadPlaces; formation: int) =
  ## Choose the best eleven for a formation, each for his own shirt.
  places.empty(formation)
  for shirt in firstEleven: places.fillShirt(shirt, places.available)
  places.giveOneShirtEach

func fill(places: var SquadPlaces; formation: int; matchLimits: Option[Limits];
          isDuringMatch: bool; withBench = false) =
  ## The same as far as today's match allows it, and if wanted also with who is on the bench.
  places.fill(formation)
  if matchLimits.isNone: return
  let limits = matchLimits.get
  if isDuringMatch:
    places.limitSubstitutions(limits.substitutionsLeft)
    places.keepSubstitutes
    places.leaveOutSentOff(limits.sentOff)
    places.putSomeoneInGoal
  else:
    if withBench:
      for shirt in limits.bench: places.fillShirt(shirt, places.available - places.wearing)
    places.limitForeigners(limits.bench, limits.foreigners)

func considers(club: Club; tendency: Tendency; formation, usual: int): bool =
  ## Does the manager think of this formation at all?
  formation == usual or formation in tendency.formations and
    (formation in usualFormations or formation == mostDefensiveFormation or
     club.personality mod habitKinds == formation mod habitKinds)

func rateTeam(places: SquadPlaces; weights: Weights): int =
  ## How good the first eleven are together.
  result = 0
  for shirt in firstEleven:
    let wearer = places.wearers[shirt]
    let spot = places.spotOf(shirt)
    if wearer.isSome: result += places.rateAt(wearer.get, spot) * weights[spot.place]

func findHabits(game: Game; club: Club): tuple[formation, style: int] =
  ## The formation that the team mostly plays in, and its style.
  result = if club.manager.isSome:
             let manager {.cursor.} = game.managers[club.manager.get]
             (manager.formation, manager.style)
           else: (club.formation, club.style)
  if result.style notin usualStyles: result.style = usualStyles.a

func chooseFormation(places: var SquadPlaces; club: Club; order: Order; limits: Option[Limits];
                     usual: int): Option[int] =
  ## The formation with the best team, the first one of equals.
  let tendency = tendencies[order.wish]
  let weights = tendency.weigh
  var highest = low(int)
  result = none(int)
  for formation in 0 .. allFormations.high:
    if not club.considers(tendency, formation, usual): continue
    places.fill(formation, limits, order.isDuringMatch)
    var value = places.rateTeam(weights)
    if formation == usual: value = value * tendency.habit div 100
    if value > highest: (result, highest) = (some(formation), value)

func dress(club: var Club; places: SquadPlaces) =
  ## Give the shirts to those who were chosen.
  club.emptyShirts
  club.takeFormation(places.formation)
  for number, shirt in club.shirts.mpairs: shirt.wearer = places.playerIn(number)

func chooseTeam*(game: Game; match: Match; order: Order; random: var Random;
                 strangersAtHome = false): Club =
  ## The club of the order with its team for the next match, or with the changes during the match.
  ## For `strangersAtHome` see `isFromElsewhere`.
  result = game.clubs[order.club]
  let hasMatch = result.matchPhase != noMatch
  let limits = if hasMatch: some(game.findLimits(match, order.side)) else: none(Limits)
  let (usual, style) = game.findHabits(result)
  result.currentStyle = style
  var places = game.findPlaces(match, order.club, order.side, order.isDuringMatch)
  let formation = places.chooseFormation(result, order, limits, usual)
  places.fill(formation.get, limits, order.isDuringMatch, withBench = true)
  result.dress(places)
  if hasMatch:
    var lineup = newLineup(result, limits.get.bench.len, match.teams[order.side].appearances)
    game.chooseCaptain(order.club, lineup, random, strangersAtHome)
    game.chooseTakers(order.club, lineup, random)
    result = lineup.club
