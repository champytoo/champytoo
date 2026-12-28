## Where on the pitch a player plays best.

from std/strutils import join
from std/sequtils import mapIt
import ../players

type
  MidfieldPlace = enum
    notInMidfield, defensive, attacking, inTheMiddle
  Role = enum
    ## What a player is called for the places that suit him.
    asSweeper, asDefender, asDefensiveMidfielder, asAttackingMidfielder, asMidfielder, asStriker,
    asForward
  Wording = object
    ## How to say where somebody plays.
    keeper: string
    roles: array[Role, string]
    sides: array[Side, string]

const
  letters = Wording(keeper: "GK", roles: ["SW", "D", "DM", "AM", "M", "S", "F"],
                    sides: ["R", "L", "C"])
  words = Wording(keeper: "Goalkeeper",
                  roles: ["Sweeper", "Defender", "Defensive Midfielder", "Attacking Midfielder",
                          "Midfielder", "Striker", "Forward"],
                  sides: ["Right", "Left", "Centre"])
  ownPlace* = 2 ## how well a place or side of his own suits a player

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

func listRoles(player: Player): seq[Role] =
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

func listSides(player: Player): seq[Side] =
  result = @[]
  for side, fit in player.sides:
    if fit.isOwn: result.add side

func describePositions*(player: Player): string =
  ## All in a few letters, such as `GK`, `D/DM C` or `S C`.
  if player.positions[goalkeeper].isOwn: return letters.keeper
  player.listRoles.mapIt(letters.roles[it]).join("/") & " " &
    player.listSides.mapIt(letters.sides[it]).join

func spellPositions*(player: Player): string =
  ## The same in words, such as `Defender/Midfielder (Right/Centre)`.
  if player.positions[goalkeeper].isOwn: return words.keeper
  player.listRoles.mapIt(words.roles[it]).join("/") & " (" &
    player.listSides.mapIt(words.sides[it]).join("/") & ")"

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
