## Facts about a player that the database does not know, made up when a game begins: when he was
## born and where he plays.

import ../[calendar, lists, players, random]
import ../teams/positions
import profiles

const
  unknownYear = 1900
  youngestAge = 16
  youngestYear = 1981 ## for somebody who would be younger still
  sweeperLimit = 3 ## how well a defender can play behind the others is below this
  britishSweeperLimit = 2 ## where next to no team plays with a sweeper

func drawOther*(others: Others; random: var Random): Profile =
  others.look(PlayerId(random.below(others.count)))

func completeBirth*(player: var Player; today: Date; others: Others; random: var Random) =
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

func completePositions*(player: var Player; isBritish: bool; random: var Random) =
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

func completeSides*(player: var Player; random: var Random) =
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

func fitPlacesTogether*(player: var Player) =
  ## Whoever plays in two places also plays between them, and a sweeper plays in the middle.
  template fit(position: Position): untyped = player.positions[position]
  if fit(defender) == ownPlace and fit(midfielder) == ownPlace: fit(anchor) = ownPlace
  if fit(anchor) == ownPlace and fit(defender) < ownPlace and fit(midfielder) < ownPlace:
    fit(midfielder) = ownPlace
  if fit(sweeper) == ownPlace and player.sides[center] < ownPlace: player.sides[center] = ownPlace
