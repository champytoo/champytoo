## The computer chooses a team: the formation, who plays where, the bench, and who has which duty.
##
## Each formation that the manager may use is filled with the players who suit it best, and the one
## with the best team is taken. How well a player suits a place is in `suitability.nim`.

import std/options
import ../[bugs, games, lists, random, teams]
import ../matches/[contests, matches, team_spirit]
import ../players/skills
import availability, formations, lineups, suitability

# --- Squad places ---
# A squad while its team is chosen: who may play, how well each suits each place, and who has which
# shirt so far.

type
  Member = range[0 .. 63]
    ## A player by his place in the squad. There are not so many, but sets of up to 64 are fastest.
  Members = set[Member]
  SquadPlaces = object
    players: array[mostSquadPlayers, PlayerId]
    ratings: array[mostSquadPlayers, Ratings]
    everybody: Members
    available: Members ## those who can play
    goalkeepersOnly: Members ## of them, those who come on in goal or not at all
    foreigners: Members
    onBench, onPitch, cameOn: Members ## now, if the match is on
    formation: int
    wearers: array[1 .. shirtCount, Option[Member]] ## of each shirt
  Exchange = object
    ## A shirt that somebody has to give up, and who gets it then, if anybody can.
    shirt: Option[int]
    coming: Option[Member]

const
  firstEleven = 1 .. lineupSize
  goalkeeperShirt = 1
  reserveGoalkeeperShirt = 13

func addToMatch(places: var SquadPlaces; member: Member; shirt: int; appearance: Appearance) =
  ## Note what somebody does in the match that is on.
  if appearance.isOnPitch: places.onPitch.incl member
  case appearance.status
  of onBench: places.onBench.incl member
  of cameOn: places.cameOn.incl member
  of replaced, carriedOff, sentOff, injured, playing: discard
  if shirt == reserveGoalkeeperShirt: places.goalkeepersOnly.incl member

func findPlaces(game: Game; match: Match; id: ClubId; side: MatchSide;
                 isDuringMatch: bool): SquadPlaces =
  ## The squad of a club that is a side of the match. Nobody has a shirt yet. During the match only
  ## those can play who are on the pitch or on the bench.
  template club: untyped = game.clubs[id]
  let occasion = game.findOccasion(match, id, side)
  result = SquadPlaces()
  for i in 0 ..< club.squadSize:
    if club.squad[i].isNone or club.squad.find(club.squad[i]) < i: continue # or there twice
    let number = club.squad[i].get
    template player: untyped = game.players[number]
    var appearance = none(Appearance)
    if isDuringMatch and player.matchShirt != 0:
      appearance = some(match.teams[side].appearances[player.matchShirt])
      result.addToMatch(i, player.matchShirt, appearance.get)
    result.players[i] = number
    result.ratings[i] = player.rate(occasion, appearance)
    result.everybody.incl i
    if not player.isUnavailable: result.available.incl i
    if game.isForeigner(player, id): result.foreigners.incl i
  if isDuringMatch: result.available = result.available * (result.onBench + result.onPitch)

func empty(places: var SquadPlaces; formation: int) =
  ## Take back all shirts, to begin with another formation.
  places.formation = formation
  reset places.wearers

func wearing(places: SquadPlaces): Members =
  ## Those who have a shirt.
  result = {}
  for wearer in places.wearers:
    if wearer.isSome: result.incl wearer.get

func playerIn(places: SquadPlaces; shirt: int): Option[PlayerId] =
  ## Who has a shirt.
  if places.wearers[shirt].isSome: some(places.players[places.wearers[shirt].get])
  else: none(PlayerId)

func spotOf(places: SquadPlaces; shirt: int): Spot =
  ## What the wearer of a shirt is wanted for.
  Spot(place: allFormations[places.formation].places[shirt],
       run: allFormations[places.formation].runs[shirt], isOnBench: shirt notin firstEleven)

func rateAt(places: SquadPlaces; member: Member; spot: Spot): int =
  ## How well a player suits it.
  places.ratings[member].at(spot)

func count(places: SquadPlaces; shirts: Slice[int]; members: Members): int =
  ## How many of these shirts one of the `members` has.
  result = 0
  for shirt in shirts:
    if places.wearers[shirt].isSome and places.wearers[shirt].get in members: inc result

func candidates(places: SquadPlaces; spot: Spot): Members =
  ## Those who may play there.
  if spot.place == goalPlace: places.available
  else: places.available - places.goalkeepersOnly

func fillShirt(places: var SquadPlaces; shirt: int; members: Members) =
  ## Give a shirt to whoever suits its place best of these.
  var best = none(Member)
  var highest = low(int)
  let spot = places.spotOf(shirt)
  for member in members * places.candidates(spot):
    let rating = places.rateAt(member, spot)
    if rating > highest: (best, highest) = (some(member), rating)
  places.wearers[shirt] = best

func findExchange(places: SquadPlaces; shirts: Slice[int]; leaving, coming: Members): Exchange =
  ## Among these shirts whose wearer has to leave, the one where someone without a shirt replaces
  ## him best, and that player. If there is nobody, the last such shirt alone.
  var highestGain = low(int)
  let free = coming - places.wearing
  result = Exchange()
  for shirt in shirts:
    let wearer = places.wearers[shirt]
    if wearer.isNone or wearer.get notin leaving: continue
    if result.coming.isNone: result.shirt = some(shirt)
    let spot = places.spotOf(shirt)
    let now = places.rateAt(wearer.get, spot)
    for member in free * places.candidates(spot):
      let gain = places.rateAt(member, spot) - now
      if gain > highestGain:
        highestGain = gain
        result = Exchange(shirt: some(shirt), coming: some(member))

func giveOneShirtEach(places: var SquadPlaces) =
  ## Who is the best for several shirts keeps the one where the others would do worst.
  for shirt in firstEleven:
    let wearer = places.wearers[shirt]
    if wearer.isNone: continue
    for _ in 2 .. places.count(firstEleven, {wearer.get}):
      let exchange = places.findExchange(firstEleven, {wearer.get}, places.everybody)
      places.wearers[exchange.shirt.get] = exchange.coming

func findWorst(places: SquadPlaces; outOfGoal: bool): Option[int] =
  ## The shirt of the first eleven whose wearer suits his place worst; `outOfGoal` spares the
  ## goalkeeper.
  var lowest = high(int)
  result = none(int)
  for shirt in firstEleven:
    let wearer = places.wearers[shirt]
    let spot = places.spotOf(shirt)
    if wearer.isNone or outOfGoal and spot.place == goalPlace: continue
    let rating = places.rateAt(wearer.get, spot)
    if rating < lowest:
      lowest = rating
      result = some(int(shirt))

# --- Duties ---
# Whom a computer manager makes captain, and whom he lets take the set pieces.
#
# Where a person leads the team but leaves the choice to the computer, chance has a say in it.

const
  noCaptain = 255 ## where nobody plays
  noTaker = -1
  captainLuck = 8
  takerLuck = 100

type Best = object
  ## The shirt with the highest rating so far, the first one of equals.
  number: Option[int]
  rating: int

func consider(best: var Best; number, rating: int) =
  if best.number.isNone or rating > best.rating: best = Best(number: some(number), rating: rating)

func rateCaptain(game: Game; team: ClubId; player: Player; luck: int; kept: set[Bug]): int =
  ## How good a captain he makes: experience, and being at home and settled there.
  let limit = player.highestSkill(player.age(game.today.get), experienceLimit)
  let basis = (8 * player.attributes[influence] + player.morale + player.attributes[consistency] +
      player.settled div 2) div 12
  let strangeness = game.countStrangeness(team, player, limit, kept)
  min(limit, basis + luck - strangeness)

func ratePenalties(player: Player): int = 10 * player.attributes[shooting] + player.usualLevel

func rateCorners(player: Player): int =
  ## Those who shoot or head well are needed in front of the goal.
  6 * player.attributes[creativity] + 4 * player.attributes[setPieces] -
    5 * player.attributes[shooting] - 5 * player.attributes[heading]

func rateFreeKicks(player: Player): int =
  5 * (player.attributes[shooting] + player.attributes[setPieces] + 2 * (player.usualLevel div 10))

func chooseCaptain(game: Game; team: ClubId; lineup: var Lineup; random: var Random;
                   kept: set[Bug]) =
  ## Make the best of those who play captain.
  let isLucky = game.isLedByHuman(team)
  var best: Best
  for number in lineup.playing:
    let luck = if isLucky: random.below(captainLuck) - random.below(captainLuck) else: 0
    template player: untyped = game.players[lineup.club.shirts[number].wearer.get]
    best.consider(number, game.rateCaptain(team, player, luck, kept))
  lineup.club.captain = best.number.get(noCaptain)
  lineup.club.isCaptainChosen = true

func chooseTakers(game: Game; team: ClubId; lineup: var Lineup; random: var Random) =
  ## Choose who takes penalties, corners and free kicks.
  let isLucky = game.isLedByHuman(team)
  func luck(random: var Random): int = (if isLucky: random.below(takerLuck) else: 0)
  var penalties, corners, freeKicks: Best
  for number in lineup.playing:
    template player: untyped = game.players[lineup.club.shirts[number].wearer.get]
    penalties.consider(number, player.ratePenalties + random.luck)
    corners.consider(number, player.rateCorners + random.luck)
    freeKicks.consider(number, player.rateFreeKicks + random.luck)
  lineup.club.penalties = penalties.number.get(noTaker)
  lineup.club.corners = corners.number.get(noTaker)
  lineup.club.freeKicks = freeKicks.number.get(noTaker)
  for number in lineup.club.nextPenalties.mitems: number = noTaker

# --- Formations and teams ---
# The best team for each formation, as far as the match allows it, and the best of these formations.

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

func numbers(names: Slice[FormationName]): Slice[int] = ord(names.a) .. ord(names.b)

const
  usualFormations = numbers(formationWith532 .. attackingWith532)
  mostDefensiveFormation = ord(ultraDefensive)
  habitKinds = 3 ## a club is open to every third of the unusual formations
  usualStyles = passingStyle .. longBallStyle
  goalWeight = 1000
  tendencies: array[Wish, Tendency] = [
    Tendency(formations: numbers(ultraDefensive .. ultraDefensive),
             defending: 6, midfieldPlay: 2, attacking: 1, habit: 105),
    Tendency(formations: numbers(defensiveWith532 .. counterAttack),
             defending: 4, midfieldPlay: 4, attacking: 1, habit: 105),
    Tendency(formations: usualFormations,
             defending: 3, midfieldPlay: 3, attacking: 3, habit: 115),
    Tendency(formations: numbers(formationWith433 .. attackingWith442),
             defending: 1, midfieldPlay: 4, attacking: 4, habit: 105),
    Tendency(formations: numbers(attackingWith442 .. allOutAttack),
             defending: 1, midfieldPlay: 2, attacking: 6, habit: 105)]
  # What each line of the pitch does for defending, midfield play and attacking.
  lineShares = [(50, 25, 15), (40, 40, 9), (20, 28, 28), (10, 15, 20), (0, 1, 10), (0, 0, 1)]

func weigh(tendency: Tendency): Weights =
  ## How much each place counts for a team that wants this.
  result[goalPlace] = goalWeight
  for place in goalPlace + 1 .. lastPlace:
    let (defense, midfield, attack) = lineShares[lineOf(place) - 1]
    result[place] = defense * tendency.defending + midfield * tendency.midfieldPlay +
        attack * tendency.attacking

func findLimits(game: Game; match: Match; side: MatchSide): Limits =
  ## What the match of today allows.
  template competition: untyped = game.competitions[match.competition.get]
  template team: untyped = match.teams[side]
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
    if value > highest:
      highest = value
      result = some(formation)

func dress(club: var Club; places: SquadPlaces) =
  ## Give the shirts to those who were chosen.
  club.emptyShirts
  club.takeFormation(places.formation)
  for number, shirt in club.shirts.mpairs: shirt.wearer = places.playerIn(number)

func chooseTeam*(game: Game; match: Match; order: Order; random: var Random;
                 kept: set[Bug] = {}): Club =
  ## The club of the order with its team for the next match, or with the changes during the match.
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
    game.chooseCaptain(order.club, lineup, random, kept)
    game.chooseTakers(order.club, lineup, random)
    result = lineup.club

# --- Chosen teams ---
# What a match needs to know once a manager has chosen a team, or changed it.

func lineupOf(contest: Contest; side: MatchSide): Lineup =
  newLineup(contest.clubOf(side), contest.lastShirt - lineupSize, contest.team(side).appearances)

func ensureCaptain*(contest: var Contest; side: MatchSide;
                    mustBeChosen = false): Option[PlayerId] =
  ## Make the best of those who play captain if whoever was it does not, or if nobody chose him and
  ## somebody should have. Returns the new one, if there is one. If nobody plays, nothing changes.
  var lineup = contest.lineupOf(side)
  let captain = lineup.club.captain
  if captain in 1 .. lineup.shirtsInUse and lineup.plays(captain) and
      (lineup.club.isCaptainChosen or not mustBeChosen): return none(PlayerId)
  contest.game.chooseCaptain(contest.team(side).club.get, lineup, contest.random,
                             contest.kept)
  if lineup.club.captain == noCaptain: return none(PlayerId)
  contest.clubOf(side) = lineup.club
  lineup.club.shirts[lineup.club.captain].wearer

func nameDuties*(contest: var Contest; side: MatchSide) =
  ## Choose the captain and those who take set pieces from who is on the pitch now.
  let id = contest.team(side).club.get
  var lineup = contest.lineupOf(side)
  contest.game.chooseCaptain(id, lineup, contest.random, contest.kept)
  contest.game.chooseTakers(id, lineup, contest.random)
  contest.clubOf(side) = lineup.club

func judgeChange*(contest: var Contest; side: MatchSide) =
  ## Work out how strong a team is now, and how hard both try.
  contest.judgeTeam(side)
  contest.judgeSkills(side)
  contest.judgeEfforts
