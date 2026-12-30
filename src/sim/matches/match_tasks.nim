## What a player has to do when the ball comes to him, and how good he is at it in a match.

import ../[games, lists]
import ../players/skills
import ../teams/suitability

type
  Delivery* = enum
    ## How the ball goes on.
    passToFeet, passIntoSpace, highBall, headerToFeet, headerIntoSpace, flickOn, dribble, shot
  Role* = enum
    ## Who has to do with a delivery: he who gives the ball, the man who gets it, and an opponent
    ## of each.
    giver, giversOpponent, receiver, receiversOpponent
  Task* = enum
    ## First the tasks of the four roles for each delivery, in the order that `taskOf` needs. For a
    ## dribble and a shot there are only the first two. The others are for one man.
    givePass, stopPass, receivePass, interceptPass,
    playIntoSpace, stopPlayIntoSpace, runForPass, followRun,
    giveHighBall, stopHighBall, receiveHighBall, clearHighBall,
    headToFeet, stopHeader, receiveHeader, interceptHeader,
    headIntoSpace, stopHeadIntoSpace, runForHeader, followRunForHeader,
    flickBallOn, stopFlickOn, receiveFlickOn, clearFlickOn,
    dribblePast, stopDribble, shoot, blockShot,
    awaitSetPiece, takeCorner, takeFreeKick, takePenalty, keepGoal, openUp, surprise, headAtGoal
  TaskSkills* = array[Task, int] ## how good somebody is at each, up to about 500
  Weights = seq[tuple[attribute: Attribute, weight: int]] ## in tenths

const
  interception: Weights = @[(positioning, 2), (tackling, 5), (technique, 3)]
  shadowing: Weights = @[(pace, 3), (positioning, 3), (tackling, 2), (technique, 2)]
  firstTouch: Weights = @[(offTheBall, 2), (technique, 8)]
  running: Weights = @[(offTheBall, 4), (pace, 4), (technique, 2)]
  aerialDefense: Weights = @[(aggression, 1), (heading, 6), (positioning, 1), (strength, 2)]
  weights: array[Task, Weights] = [
    givePass: @[(adaptability, 2), (passing, 6), (technique, 2)],
    stopPass: interception, receivePass: firstTouch, interceptPass: interception,
    playIntoSpace: @[(adaptability, 2), (passing, 6), (technique, 2)],
    stopPlayIntoSpace: shadowing, runForPass: running, followRun: shadowing,
    giveHighBall: @[(passing, 10)],
    stopHighBall: @[(determination, 2), (positioning, 2), (strength, 2), (tackling, 4)],
    receiveHighBall: @[(aggression, 1), (heading, 5), (strength, 4)],
    clearHighBall: aerialDefense,
    headToFeet: @[(heading, 5), (adaptability, 3), (technique, 2)],
    stopHeader: interception, receiveHeader: firstTouch, interceptHeader: interception,
    headIntoSpace: @[(heading, 5), (adaptability, 3), (technique, 2)],
    stopHeadIntoSpace: shadowing, runForHeader: running, followRunForHeader: shadowing,
    flickBallOn: @[(heading, 10)],
    stopFlickOn: @[(determination, 2), (heading, 4), (positioning, 3), (strength, 1)],
    receiveFlickOn: @[(aggression, 1), (heading, 7), (strength, 2)],
    clearFlickOn: aerialDefense,
    dribblePast: @[(dribbling, 10)], stopDribble: shadowing,
    shoot: @[(shooting, 10)],
    blockShot: @[(determination, 3), (positioning, 4), (tackling, 3)],
    awaitSetPiece: @[(creativity, 6), (heading, -5), (setPieces, 4), (shooting, -5)],
    takeCorner: @[(creativity, 3), (setPieces, 7)],
    takeFreeKick: @[(setPieces, 5), (shooting, 5)],
    takePenalty: @[(shooting, 10)],
    keepGoal: @[(tackling, 10)],
    openUp: @[(creativity, 10)], surprise: @[(flair, 10)], headAtGoal: @[(heading, 10)]]
  tiringOfPasses: array[givePass .. clearFlickOn, int] = [
    0, 25, 5, 20, 0, 25, 10, 20, 5, 10, 20, 10, 5, 25, 5, 20, 5, 25, 10, 20, 5, 10, 20, 10]
  roleCount = ord(high(Role)) + 1
  ease = 20 ## by how much the pressure has to exceed a value before the player goes to pieces
  basis = 300 ## what everybody can do
  nervousBasis = 130
  highestStep = 220

func taskOf*(delivery: Delivery; role: Role): Task =
  ## What the man in a role has to do. Nobody receives a dribble or a shot.
  let place = ord(delivery) * roleCount + ord(role)
  givePass.after(if delivery == shot: place - roleCount div 2 else: place)

func tiringOf*(task: Task): int =
  ## How tiring a task is.
  if task < dribblePast:
    tiringOfPasses[task]
  elif task in {dribblePast, stopDribble}: 20
  else: 0

func amplify(step: int): int =
  ## The better somebody is, the more a little better counts.
  const (lowest, firstBend, secondBend) = (139, 81, 161)
  lowest + min(step, firstBend) + 2 * clamp(step - firstBend, 0, secondBend - firstBend) +
    4 * max(step - secondBend, 0)

func sharpen(value, pressure: int; isTackling = false): int =
  ## What a value is worth in a match with so much pressure.
  let step = value + ease - pressure
  if step < 0: max(0, value div 4 + nervousBasis)
  elif isTackling: (2 * amplify(min(step, highestStep)) + basis) div 3
  else: (amplify(min(step, highestStep)) + basis) div 2

func judge(player: Player; attribute: Attribute; level, age: int): int =
  ## How good he is at something, from how well he plays today and from the attribute itself.
  let points = player.skill(attribute, age)
  case attribute
  of aggression, offTheBall, setPieces: (5 * points + level + 50) div 2
  of creativity: (6 * level div 4 + 45 + 5 * points) div 2
  of determination: (level + 70 * points) div 8
  of dribbling, flair, passing, technique: (level - 50 + 10 * points) div 2
  of heading, pace, strength: (level + 80 * points) div 9
  of adaptability: (level + 40 * points) div 5
  of positioning: (10 * points + level - 50) div 2 * 3 div 2 - 50
  of shooting: (level + 75 * points div 10) div 2 * 3 div 4 + 50
  of tackling: (level + 50 + 5 * points) div 2 * 3 div 2 - 50
  of bigOccasion, character, consistency, dirtiness, influence, injuryProneness, stamina: 0

func judgeHeaders(player: Player; level: int): int =
  ## How good he is at heading the ball into the goal.
  (level + 100 + 5 * player.attributes[heading] + 5 * player.attributes[shooting]) div 3 * 3 div 4 +
    50

func findTaskSkills*(player: Player; place, level, age, pressure: int): TaskSkills =
  ## How good a player is at each task at a place, if he plays as well as `level` today and has to
  ## bear so much pressure.
  let today = player.rateInMatch(place, level)
  var values: array[Attribute, int]
  for attribute, value in values.mpairs:
    value = player.judge(attribute, today, age).sharpen(pressure, attribute == tackling)
  result = default(TaskSkills)
  for task, skill in result.mpairs:
    if task == headAtGoal: values[heading] = player.judgeHeaders(today).sharpen(pressure)
    var sum = 0
    for (attribute, weight) in weights[task]: sum += weight * values[attribute]
    skill = sum div 10
