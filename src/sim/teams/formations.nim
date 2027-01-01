## The places on the pitch, the formations that a team can choose, and where each player is at home.

import std/sequtils
import ../[clubs, players]

# --- Places ---
# The pitch is seen from above and the team attacks upwards. Place 0 is the goal; the others are in
# six lines of five, from 1 at the left in front of the goal to 30 at the right in attack.

const
  lineupSize* = 11
  goalPlace* = 0
  lastPlace* = 30
  lineWidth* = 5

type
  Place* = range[goalPlace .. lastPlace]
  Line* = range[0 .. 6] ## the goal and the six lines of the pitch

func lineOf*(place: Place): Line = (place + lineWidth - 1) div lineWidth

func columnOf*(place: Place): range[0 .. lineWidth - 1] = (place + lineWidth - 1) mod lineWidth
  ## Where a place is in its line, from 0 at the left. The goal is in none.

# --- Formations ---
# The formations are in the order of the button, which is also that of their names. So the number of
# a formation is `ord` of its name. For each shirt, from 1 to 16, one has a place on the pitch, and
# where the player runs to from there.

type
  FormationName* = enum
    ultraDefensive = "Ultra Defensive", defensiveWith532 = "5-3-2 Defensive",
    sweeperDefensive = "Sweeper Defensive", defensiveWith442 = "4-4-2 Defensive",
    defensiveWith451 = "4-5-1 Defensive", counterAttack = "Counter Attack",
    formationWith532 = "5-3-2 Formation", sweeperWith352 = "3-5-2 Sweeper",
    formationWith352 = "3-5-2 Formation", formationWith3133 = "3-1-3-3 Formation",
    formationWith442 = "4-4-2 Formation", christmasTree = "Christmas Tree",
    diamondFormation = "Diamond Formation", formationWith433 = "4-3-3 Formation",
    attackingWith532 = "5-3-2 Attacking", attackingWith442 = "4-4-2 Attacking",
    attackingWith433 = "4-3-3 Attacking", attackingWith424 = "4-2-4 Attacking",
    allOutAttack = "All Out Attack"
  Formation* = object
    name*: FormationName
    places*, runs*: array[1 .. shirtCount, int]

const
  allFormations*: array[19, Formation] = [
    Formation(name: ultraDefensive,
              places: [0, 10, 6, 9, 3, 7, 14, 12, 13, 18, 28, 18, 0, 18, 28, 28],
              runs: [0, 25, 21, 4, 3, 2, 14, 12, 13, 23, 28, 18, 0, 18, 28, 28]),
    Formation(name: defensiveWith532,
              places: [0, 10, 6, 9, 3, 7, 19, 13, 29, 27, 17, 28, 0, 18, 28, 8],
              runs: [0, 25, 21, 9, 13, 7, 30, 13, 29, 27, 26, 28, 0, 18, 28, 8]),
    Formation(name: sweeperDefensive,
              places: [0, 15, 11, 9, 7, 3, 19, 18, 29, 27, 17, 28, 0, 18, 28, 8],
              runs: [0, 30, 26, 9, 7, 13, 24, 18, 29, 27, 22, 28, 0, 18, 28, 8]),
    Formation(name: defensiveWith442,
              places: [0, 10, 6, 9, 7, 14, 20, 12, 29, 27, 16, 28, 0, 8, 18, 18],
              runs: [0, 10, 6, 9, 7, 24, 20, 22, 29, 27, 16, 28, 0, 8, 18, 18]),
    Formation(name: defensiveWith451,
              places: [0, 10, 6, 9, 7, 13, 20, 19, 28, 17, 16, 28, 0, 28, 18, 8],
              runs: [0, 10, 6, 9, 7, 13, 24, 29, 28, 27, 22, 28, 0, 28, 18, 8]),
    Formation(name: counterAttack,
              places: [0, 15, 11, 8, 9, 7, 14, 12, 19, 17, 28, 28, 0, 28, 8, 18],
              runs: [0, 30, 26, 8, 9, 7, 25, 21, 29, 27, 23, 28, 0, 28, 8, 18]),
    Formation(name: formationWith532,
              places: [0, 15, 11, 9, 8, 7, 19, 18, 29, 27, 17, 28, 0, 18, 28, 8],
              runs: [0, 25, 21, 9, 8, 7, 19, 23, 29, 27, 17, 28, 0, 18, 28, 8]),
    Formation(name: sweeperWith352,
              places: [0, 9, 3, 7, 19, 17, 20, 18, 29, 27, 16, 28, 0, 8, 28, 8],
              runs: [0, 9, 13, 7, 19, 17, 20, 23, 29, 27, 16, 28, 0, 8, 28, 8]),
    Formation(name: formationWith352,
              places: [0, 9, 8, 7, 19, 17, 20, 18, 29, 27, 16, 28, 0, 8, 28, 8],
              runs: [0, 9, 8, 7, 19, 17, 20, 23, 29, 27, 16, 28, 0, 8, 28, 8]),
    Formation(name: formationWith3133,
              places: [0, 10, 6, 8, 13, 18, 19, 17, 25, 21, 28, 0, 8, 18, 28, 28],
              runs: [0, 15, 11, 8, 8, 23, 29, 27, 25, 21, 28, 0, 8, 18, 28, 28]),
    Formation(name: formationWith442,
              places: [0, 10, 6, 9, 7, 19, 20, 17, 29, 27, 16, 28, 0, 8, 18, 18],
              runs: [0, 10, 6, 9, 7, 19, 30, 17, 29, 27, 26, 28, 0, 8, 18, 18]),
    Formation(name: christmasTree,
              places: [0, 10, 6, 9, 7, 13, 20, 23, 28, 18, 16, 28, 0, 8, 18, 18],
              runs: [0, 15, 11, 9, 7, 13, 25, 28, 28, 23, 21, 28, 0, 8, 18, 18]),
    Formation(name: diamondFormation,
              places: [0, 10, 6, 9, 7, 13, 20, 23, 29, 27, 16, 28, 0, 8, 18, 18],
              runs: [0, 10, 6, 9, 7, 18, 25, 18, 29, 27, 21, 28, 0, 8, 18, 18]),
    Formation(name: formationWith433,
              places: [0, 10, 6, 9, 7, 18, 19, 28, 29, 27, 17, 18, 0, 8, 28, 18],
              runs: [0, 15, 11, 9, 7, 18, 19, 28, 30, 26, 17, 18, 0, 8, 28, 18]),
    Formation(name: attackingWith532,
              places: [0, 15, 11, 9, 8, 7, 19, 23, 29, 27, 17, 28, 0, 18, 28, 8],
              runs: [0, 25, 21, 9, 3, 7, 30, 28, 29, 27, 26, 28, 0, 18, 28, 8]),
    Formation(name: attackingWith442,
              places: [0, 10, 6, 9, 7, 19, 25, 17, 29, 27, 21, 28, 0, 8, 18, 18],
              runs: [0, 15, 11, 9, 7, 14, 30, 12, 29, 27, 26, 28, 0, 8, 18, 18]),
    Formation(name: attackingWith433,
              places: [0, 10, 6, 9, 7, 18, 19, 28, 29, 27, 17, 18, 0, 8, 28, 18],
              runs: [0, 20, 16, 9, 7, 18, 30, 28, 29, 27, 26, 18, 0, 8, 28, 18]),
    Formation(name: attackingWith424,
              places: [0, 10, 6, 9, 7, 19, 30, 17, 29, 27, 26, 18, 0, 8, 18, 8],
              runs: [0, 10, 6, 9, 7, 14, 24, 12, 29, 27, 22, 18, 0, 8, 18, 8]),
    Formation(name: allOutAttack,
              places: [0, 9, 7, 8, 20, 16, 18, 26, 30, 29, 27, 8, 0, 18, 10, 6],
              runs: [0, 10, 6, 8, 14, 12, 18, 26, 30, 29, 27, 8, 0, 18, 10, 6])]

func isWide(place: Place): bool = place.columnOf in [0, lineWidth - 1]

func countLines*(places: array[1 .. shirtCount, int]): seq[int] =
  ## How many of the first eleven play in each part of a formation from the defense to the attack,
  ## as people write it: 4, 4 and 2. A sweeper and wing-backs count as defenders. Wingers count as
  ## attackers, unless somebody plays between them.
  const
    (sweeperLine, defense, wingBackLine, wingerLine, attack) = (1, 2, 3, 5, 6)
    mostBesideWingBacks = 3
  var all, wide: array[Line, int]
  for place in places[1 .. lineupSize]:
    inc all[place.lineOf]
    if place.isWide: inc wide[place.lineOf]
  func move(all: var array[Line, int]; count: int; origin, target: Line) =
    all[origin] -= count
    all[target] += count
  all.move(all[sweeperLine], sweeperLine, defense)
  if all[defense] <= mostBesideWingBacks: all.move(wide[wingBackLine], wingBackLine, defense)
  if all[wingerLine] == wide[wingerLine]: all.move(wide[wingerLine], wingerLine, attack)
  all[defense .. attack].filterIt(it > 0)

# --- Playing roles ---
# Where on the pitch a player plays best.

type
  MidfieldPlace = enum
    notInMidfield, defensive, attacking, inTheMiddle
  PlayingRole* = enum
    ## What a player is called for the places that suit him.
    asSweeper, asDefender, asDefensiveMidfielder, asAttackingMidfielder, asMidfielder, asStriker,
    asForward

const ownPlace* = 2 ## how well a place or side of his own suits a player

func isOwn(fit: Fit): bool = fit == ownPlace

func isSweeper(player: Player): bool =
  ## Is he at home behind the defense?
  player.positions[sweeper].isOwn and player.sides[center].isOwn

func isStriker(player: Player): bool =
  ## Does he play in the middle of the attack, and nowhere else in it?
  player.positions[attacker].isOwn and player.positions[support] < ownPlace and
    player.sides[leftSide] == 0 and player.sides[rightSide] == 0 and player.sides[center].isOwn

func isForward(player: Player): bool =
  ## Does he play in the attack in any other way?
  player.positions[attacker].isOwn or
    (player.positions[support].isOwn and player.positions[midfielder] < ownPlace)

func midfieldPlace(player: Player): MidfieldPlace =
  template has(position: Position): bool = player.positions[position].isOwn
  if has(anchor) and player.positions[defender] < ownPlace: defensive
  elif has(midfielder) and has(support) and player.positions[anchor] < ownPlace: attacking
  elif has(midfielder): inTheMiddle
  else: notInMidfield

func listRoles*(player: Player): seq[PlayingRole] =
  ## All that he is at home in, from the back to the front.
  result = @[]
  if player.isSweeper: result.add asSweeper
  if player.positions[defender].isOwn: result.add asDefender
  case player.midfieldPlace
  of defensive: result.add asDefensiveMidfielder
  of attacking: result.add asAttackingMidfielder
  of inTheMiddle: result.add asMidfielder
  of notInMidfield: discard
  if player.isStriker: result.add asStriker
  elif player.isForward: result.add asForward

func listSides*(player: Player): seq[Side] =
  ## The sides that suit him.
  result = @[]
  for side, fit in player.sides:
    if fit.isOwn: result.add side

func rankPositions*(player: Player): int =
  ## How far back he plays, to list a team from the goalkeeper to the strikers.
  if player.isGoalkeeper: return 35
  let place =
    if player.isStriker: 1
    elif player.isForward: 5
    elif player.midfieldPlace == defensive: 20
    elif player.midfieldPlace == attacking: 10
    elif player.midfieldPlace == inTheMiddle: 15
    elif player.positions[defender].isOwn: 25
    elif player.isSweeper: 30
    else: 0
  let side = if player.sides[rightSide].isOwn: 2 elif player.sides[leftSide].isOwn: 1 else: 0
  place + side
