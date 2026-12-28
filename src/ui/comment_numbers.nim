## Which comment fits what somebody does in a match.
##
## The numbers of the comments are those of the game's file. Where several belong together only the
## first one has a name here, and those behind it have the same order as the values of an enum.

import std/options
import ../sim/matches/[contests, pitch]

type Stops = object
  ## The comments on a ball that is stopped in some way. Those for a goalkeeper come behind these.
  behind, away: int

const
  dribbles = 303
  shootsFromAfar = 304
  crosses: array[passToFeet .. flickOn, int] = [305, 305, 307, 309, 309, 309]
  crossToNearPost = 306
  crossToFarPost = 308
  forwardBalls: array[passToFeet .. flickOn, int] = [310, 311, 313, 314, 314, 316]
    ## before the goal
  balls: array[passToFeet .. flickOn, int] = [312, 312, 312, 315, 315, 315] ## anywhere else
  comesToNothing = 317

  dribbleStops = Stops(behind: 400, away: 401)
  shotStops = Stops(behind: 402, away: 403)
  crossStops = Stops(behind: 404, away: 405)
  highStops = Stops(behind: 408, away: 409)
  passStops = Stops(behind: 412, away: 413)
  reboundStops = Stops(behind: 416, away: 417)
  highReboundStops = Stops(behind: 420, away: 421)
  forKeeper = 2 ## so much further on are the ones for him
  rushesOut = 414
  hacksBehind = 416
  staysLoose = 424
  keeperLosesIt = 410
  defensiveMistake = 430
  onTheLineFirst = 455
  beforeGoalFirst = 457

  penaltyShot* = 500
  slidesIn = 501
  divesIn = 502
  isThrough* = 503
  shoots* = 504
  shootsRebound = 505
  ownGoalLow = 550
  ownGoalHigh = 551
  mixUp = 552

  plainGoal = 600
  cleanGoal = 601
  touchedGoal = 602
  goalByPenalty = 604
  ownGoal = 605
  stunningGoal = 606
  emphaticGoal = 607
  goalComments* = plainGoal .. emphaticGoal
  missFirst = 700
  penaltyMissedWide = 710

  plainSaved = 800
  superblySaved = 801
  savedBehind = 802
  parried = 804
  penaltySaved = 805
  handballs = 900
  fouls = 903
  highFoul = 3 ## so much further on are those in the air
  dissents = 909
  foulsBadly = 910
  hitsSomebody = 911
  substitution = 1200
  tacticalChange = 1206

  penalties* = {penaltyKick, shootoutPenalty}
  interceptions = {interceptPass, followRun, interceptHeader, followRunForHeader}
  aerialClearances = {clearHighBall, clearFlickOn}
  firstWingRow = 3 ## from the own goal; from there on a ball from the side is a cross
  firstRowBeforeGoal = 4

func isFromWing(zone: Zone): bool = zone.row >= firstWingRow and not zone.isCentral

func isBeforeGoal(zone: Zone): bool = zone.row >= firstRowBeforeGoal and zone.isCentral

func isAtNearPost(event: Event): bool =
  ## Does a cross go to the half of the goal area that is on its side?
  event.target == zoneAt(Zone.high.row, if event.zone.column == 0: 1 else: 2)

func numberOfBall*(event: Event; random: var Random): Option[int] =
  ## Somebody has the ball and does something with it.
  let delivery = event.delivery
  if delivery == dribble: some(dribbles)
  elif delivery == shot: some(shootsFromAfar)
  elif event.chance == noChance:
    if delivery == highBall and event.restart in {freeKickNearGoal, cornerKick}:
      some(comesToNothing)
    else: none(int)
  elif not event.zone.isFromWing:
    some(if event.zone.isBeforeGoal: forwardBalls[delivery] else: balls[delivery])
  elif delivery in {passToFeet, passIntoSpace, highBall} and not random.isOneIn(3):
    some(if event.isAtNearPost: crossToNearPost else: crossToFarPost)
  else: some(crosses[delivery])

func findStops(event: Event): Option[Stops] =
  ## The comments for the way in which somebody stops the ball in his task.
  let task = event.task
  if event.restart == looseBall:
    if task in interceptions: some(reboundStops)
    elif task in aerialClearances: some(highReboundStops)
    else: none(Stops)
  elif task == stopDribble: some(dribbleStops)
  elif task == blockShot: some(shotStops)
  elif not event.endsChance: none(Stops)
  elif task in {stopPass, stopPlayIntoSpace, stopHighBall}: some(passStops)
  elif task in {stopHeader, stopHeadIntoSpace, stopFlickOn} + aerialClearances: some(highStops)
  elif task in interceptions: some(if event.zone.isFromWing: crossStops else: passStops)
  else: none(Stops)

func numberOfStop*(event: Event; isKeeper: bool): Option[int] =
  ## Somebody stops the ball.
  let forHim = if isKeeper: forKeeper else: 0
  case event.stopping
  of byMistake: return some(defensiveMistake + forHim)
  of onTheLine: return some(onTheLineFirst + ord(isKeeper))
  of beforeTheGoal: return some(beforeGoalFirst + ord(isKeeper))
  of byDuty: discard
  let stops = event.findStops
  if stops.isNone: return
  if event.outcome == looseBall and event.restart != looseBall:
    return some(if isKeeper: keeperLosesIt else: staysLoose)
  let isBehind = event.outcome == cornerKick
  if isKeeper and stops.get in [dribbleStops, shotStops]:
    # There is nothing for a goalkeeper but these two.
    if not isBehind: return some(stops.get.away)
    return some(if stops.get == dribbleStops: rushesOut else: hacksBehind)
  some((if isBehind: stops.get.behind else: stops.get.away) + forHim)

func numberOfShot*(event: Event): Option[int] =
  if event.restart == looseBall: some(shootsRebound)
  elif event.restart in penalties: some(penaltyShot)
  elif event.attempt == dribbledThrough: some(shoots)
  elif event.attempt == fromAfar: none(int) # it was said when he played the ball
  elif event.zone.isFromWing:
    some(if event.attempt in {passedTo, runThrough}: slidesIn else: divesIn)
  else: some(if event.attempt == runThrough: isThrough else: shoots)

func numberOfOwnGoal*(event: Event): int =
  if not event.zone.isFromWing: mixUp
  elif event.attempt in {passedTo, runThrough}: ownGoalLow
  else: ownGoalHigh

func isHigh(height: Height; random: var Random): bool =
  ## Where it can be either, chance decides which it is said to be.
  height == high or height == anyHeight and not random.isOneIn(2)

func numberOfGoal*(event: Event; random: var Random): int =
  if event.restart in penalties: goalByPenalty
  elif event.isOwnGoal: ownGoal
  elif event.restart == looseBall: plainGoal
  else:
    case event.finish
    of plainFinish: plainGoal
    of cleanFinish: cleanGoal
    of touchedFinish: touchedGoal + ord(event.height.isHigh(random))
    of stunningFinish: stunningGoal
    of emphaticFinish: emphaticGoal

func numberOfMiss*(event: Event; random: var Random): int =
  if event.restart in penalties: penaltyMissedWide
  else: missFirst + 2 * ord(event.miss) + ord(event.height.isHigh(random))

func numberOfSave*(event: Event; random: var Random): int =
  if event.restart in penalties: return penaltySaved
  case event.save
  of superbSave: superblySaved
  of easySave, plainSave: plainSaved
  of saveBehind: savedBehind + ord(event.height.isHigh(random))
  of parry: parried

func placeOfFoul(event: Event; random: var Random): int =
  ## Whether it is said that it was in the penalty area, 1, or against the last man, 2.
  if event.isPenalty and (not event.isLastMan or random.isOneIn(2)): 1
  elif event.isLastMan: 2
  else: 0

func numberOfFoul*(event: Event; random: var Random): Option[int] =
  case event.foul
  of noFoul: none(int)
  of handball: some(handballs + event.placeOfFoul(random))
  of plainFoul:
    some(fouls + event.placeOfFoul(random) + (if event.isInAir: highFoul else: 0))
  of dissent: some(dissents)
  of badFoul: some(foulsBadly)
  of violence: some(hitsSomebody)

func numberOfChange*(event: Event): int =
  if event.coming.len == 0: tacticalChange + ord(event.change)
  else: substitution + 2 * ord(event.change) + ord(event.coming.len > 1)
