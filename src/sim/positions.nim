## Where on the pitch a player plays best.

from std/strutils import join
import players

type MidfieldPlace = enum
  notInMidfield, defensive, attacking, inTheMiddle

const ownPlace = 2 ## how well a place or side of his own suits a player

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

func describePositions*(player: Player): string =
  ## All in a few letters, such as `GK`, `D/DM C` or `S C`.
  if player.positions[goalkeeper].isOwn: return "GK"
  var places: seq[string]
  if player.isSweeper: places.add "SW"
  if player.positions[defender].isOwn: places.add "D"
  case player.midfieldPlace
  of defensive: places.add "DM"
  of attacking: places.add "AM"
  of inTheMiddle: places.add "M"
  of notInMidfield: discard
  if player.isStriker: places.add "S"
  elif player.isForward: places.add "F"
  result = places.join("/") & " "
  for side, letter in [rightSide: 'R', leftSide: 'L', center: 'C']:
    if player.sides[side].isOwn: result.add letter

func rankPositions*(player: Player): int =
  ## How far back he plays, to list a team from the goalkeeper to the strikers.
  if player.positions[goalkeeper].isOwn: return 35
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
