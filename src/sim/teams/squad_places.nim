## A squad while its team is chosen: who may play, how well each suits each place, and who has which
## shirt so far.

import std/options
import ../games
import ../matches/matches
import ../transfers/foreigners
import formations, suitability

type
  Member* = range[0 .. 63]
    ## A player by his place in the squad. There are not so many, but sets of up to 64 are fastest.
  Members* = set[Member]
  SquadPlaces* = object
    players: array[mostSquadPlayers, PlayerId]
    ratings: array[mostSquadPlayers, Ratings]
    everybody*: Members
    available*: Members ## those who can play
    goalkeepersOnly: Members ## of them, those who come on in goal or not at all
    foreigners*: Members
    onBench*, onPitch*, cameOn*: Members ## now, if the match is on
    formation*: int
    wearers*: array[1 .. shirtCount, Option[Member]] ## of each shirt
  Exchange* = object
    ## A shirt that somebody has to give up, and who gets it then, if anybody can.
    shirt*: Option[int]
    coming*: Option[Member]

const
  firstEleven* = 1 .. 11
  goalkeeperShirt* = 1
  reserveGoalkeeperShirt = 13

func addToMatch(places: var SquadPlaces; member: Member; shirt: int; appearance: Appearance) =
  ## Note what somebody does in the match that is on.
  if appearance.isOnPitch: places.onPitch.incl member
  case appearance.status
  of onBench: places.onBench.incl member
  of cameOn: places.cameOn.incl member
  of replaced, carriedOff, sentOff, injured, playing: discard
  if shirt == reserveGoalkeeperShirt: places.goalkeepersOnly.incl member

func findPlaces*(game: Game; match: Match; id: ClubId; side: MatchSide;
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

func empty*(places: var SquadPlaces; formation: int) =
  ## Take back all shirts, to begin with another formation.
  places.formation = formation
  reset places.wearers

func wearing*(places: SquadPlaces): Members =
  ## Those who have a shirt.
  result = {}
  for wearer in places.wearers:
    if wearer.isSome: result.incl wearer.get

func playerIn*(places: SquadPlaces; shirt: int): Option[PlayerId] =
  ## Who has a shirt.
  if places.wearers[shirt].isSome: some(places.players[places.wearers[shirt].get])
  else: none(PlayerId)

func spotOf*(places: SquadPlaces; shirt: int): Spot =
  ## What the wearer of a shirt is wanted for.
  Spot(place: allFormations[places.formation].places[shirt],
       run: allFormations[places.formation].runs[shirt], isOnBench: shirt notin firstEleven)

func rateAt*(places: SquadPlaces; member: Member; spot: Spot): int =
  ## How well a player suits it.
  places.ratings[member].at(spot)

func count*(places: SquadPlaces; shirts: Slice[int]; members: Members): int =
  ## How many of these shirts one of the `members` has.
  result = 0
  for shirt in shirts:
    if places.wearers[shirt].isSome and places.wearers[shirt].get in members: inc result

func candidates(places: SquadPlaces; spot: Spot): Members =
  ## Those who may play there.
  if spot.place == goalPlace: places.available
  else: places.available - places.goalkeepersOnly

func fillShirt*(places: var SquadPlaces; shirt: int; members: Members) =
  ## Give a shirt to whoever suits its place best of these.
  var best = none(Member)
  var highest = low(int)
  let spot = places.spotOf(shirt)
  for member in members * places.candidates(spot):
    let rating = places.rateAt(member, spot)
    if rating > highest: (best, highest) = (some(member), rating)
  places.wearers[shirt] = best

func findExchange*(places: SquadPlaces; shirts: Slice[int]; leaving, coming: Members): Exchange =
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

func giveOneShirtEach*(places: var SquadPlaces) =
  ## Who is the best for several shirts keeps the one where the others would do worst.
  for shirt in firstEleven:
    let wearer = places.wearers[shirt]
    if wearer.isNone: continue
    for _ in 2 .. places.count(firstEleven, {wearer.get}):
      let exchange = places.findExchange(firstEleven, {wearer.get}, places.everybody)
      places.wearers[exchange.shirt.get] = exchange.coming

func findWorst*(places: SquadPlaces; outOfGoal: bool): Option[int] =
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
