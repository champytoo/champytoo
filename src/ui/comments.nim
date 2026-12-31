## What is said about a match while somebody watches it.

import std/[options, sequtils]
import ../io/sound_files
import ../sim/matches/[contests, pitch]
import names

# --- Comment numbers ---
# Which comment fits what somebody does in a match.
#
# The numbers of the comments are those of the game's file. Where several belong together only the
# first one has a name here, and those behind it have the same order as the values of an enum.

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

  penaltyShot = 500
  slidesIn = 501
  divesIn = 502
  isThrough = 503
  shoots = 504
  shootsRebound = 505
  ownGoalLow = 550
  ownGoalHigh = 551
  mixUp = 552

  plainGoal* = 600
  cleanGoal = 601
  touchedGoal = 602
  goalByPenalty = 604
  ownGoal = 605
  stunningGoal* = 606 ## was a plain one before 97/98, and so was the next
  emphaticGoal* = 607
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

func numberOfBall(event: Event; random: var Random): Option[int] =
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

func numberOfStop(event: Event; isKeeper: bool): Option[int] =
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

func numberOfShot(event: Event): Option[int] =
  if event.restart == looseBall: some(shootsRebound)
  elif event.restart in penalties: some(penaltyShot)
  elif event.attempt == dribbledThrough: some(shoots)
  elif event.attempt == fromAfar: none(int) # it was said when he played the ball
  elif event.zone.isFromWing:
    some(if event.attempt in {passedTo, runThrough}: slidesIn else: divesIn)
  else: some(if event.attempt == runThrough: isThrough else: shoots)

func numberOfOwnGoal(event: Event): int =
  if not event.zone.isFromWing: mixUp
  elif event.attempt in {passedTo, runThrough}: ownGoalLow
  else: ownGoalHigh

func isHigh(height: Height; random: var Random): bool =
  ## Where it can be either, chance decides which it is said to be.
  height == high or height == anyHeight and not random.isOneIn(2)

func numberOfGoal(event: Event; random: var Random): int =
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

func numberOfMiss(event: Event; random: var Random): int =
  if event.restart in penalties: penaltyMissedWide
  else: missFirst + 2 * ord(event.miss) + ord(event.height.isHigh(random))

func numberOfSave(event: Event; random: var Random): int =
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

func numberOfFoul(event: Event; random: var Random): Option[int] =
  case event.foul
  of noFoul: none(int)
  of handball: some(handballs + event.placeOfFoul(random))
  of plainFoul:
    some(fouls + event.placeOfFoul(random) + (if event.isInAir: highFoul else: 0))
  of dissent: some(dissents)
  of badFoul: some(foulsBadly)
  of violence: some(hitsSomebody)

func numberOfChange(event: Event): int =
  if event.coming.len == 0: tacticalChange + ord(event.change)
  else: substitution + 2 * ord(event.change) + ord(event.coming.len > 1)

# --- Comments ---
# The comment that fits an event, and the names in it.

type
  Comment* = object
    number*: int ## of the lines to choose from
    side*: Option[MatchSide] ## in whose colors it is
    names*: seq[string] ## to put into the line, one after the other
    isSingle*: bool ## only a line that is a single piece will do

const
  goalAgain = 4
  setPieceGivenFirst = 100
  setPieceDeniedFirst = 200
  otherSetPieces = 3 ## that are given or denied, behind the first one
  setPieceTaken = 300
  disallowed = 650
  penaltyAgain = 651
  cardFirst = 1000
  yellowComments* = 1001 .. 1002
  redComments* = 1003 .. 1005
  injuryFirst = 1100
  halfTime = 1300
  fullTime = 1400
  normalTime = 1500
  extraHalfTime = 1600
  shootoutStarts = 1700
  winByAwayGoals = 1800
  winShootout = 1900
  winSuddenDeath = 2000

func nameOf(contest: Contest; side: MatchSide; shirt: int): string =
  describeWearer(contest.clubOf(side), contest.game.players, shirt, contest.lastShirt)

func nameOf(contest: Contest; side: MatchSide): string = contest.clubOf(side).shortName

func listPlayers(contest: Contest; side: MatchSide; shirts: seq[int]): string =
  ## Several players with the numbers of their shirts.
  shirts.mapIt($it & " " & contest.nameOf(side, it)).joinNames

func isFromFreeKick(event: Event): bool =
  event.kind == ballPlayed and event.restart in {freeKick, freeKickNearGoal, cornerKick}

func nameTaker*(contest: Contest; event: Event): Option[Comment] =
  ## Before a free kick or a corner is described it is said who takes it.
  if not event.isFromFreeKick: return
  some(Comment(number: setPieceTaken + ord(event.restart) - ord(freeKick), side: some(event.side),
               names: @[contest.wearerOf(event.side, event.shirt).fullName]))

func commentOnBall(contest: Contest; event: Event; random: var Random): Option[Comment] =
  let number = event.numberOfBall(random)
  if number.isSome:
    some(Comment(number: number.get, side: some(event.side),
                 names: @[contest.nameOf(event.side, event.shirt)],
                 isSingle: event.isFromFreeKick and event.delivery != shot))
  else: none(Comment)

func commentOnShot(contest: Contest; event: Event): Option[Comment] =
  let number = event.numberOfShot
  if number.isNone: return
  let name = if number.get == penaltyShot: contest.wearerOf(event.side, event.shirt).fullName
             else: contest.nameOf(event.side, event.shirt)
  let names = if number.get in [isThrough, shoots]: @[name, contest.nameOf(event.side.other,
                                                                          event.other)]
              else: @[name]
  some(Comment(number: number.get, side: some(event.side), names: names))

func commentOnFoul(contest: Contest; event: Event; random: var Random): Option[Comment] =
  let number = event.numberOfFoul(random)
  if number.isNone: return
  var names = @[contest.nameOf(event.side, event.shirt)]
  if event.other != 0: names.add contest.nameOf(event.side.other, event.other)
  some(Comment(number: number.get, side: some(event.side), names: names))

func commentOn*(contest: Contest; event: Event; random: var Random): Option[Comment] =
  ## What there is to say about an event. Chance decides between some that fit.
  let side = event.side
  func say(number: int; names: varargs[string]): Option[Comment] =
    some(Comment(number: number, side: some(side), names: @names))
  func announce(number: int): Option[Comment] = some(Comment(number: number))
  template name: string = contest.nameOf(side, event.shirt)
  template team: string = contest.nameOf(side)
  case event.kind
  of kickOffEvent:
    say(if event.given == kickOffAfterGoal: goalAgain else: ord(contest.match.period), team)
  of setPieceGiven: say(setPieceGivenFirst + ord(event.given) - ord(freeKick), team)
  of setPieceDenied: say(setPieceDeniedFirst + ord(event.given) - ord(freeKick), team)
  of ballPlayed: contest.commentOnBall(event, random)
  of ballStopped:
    let number = event.numberOfStop(isKeeper = contest.isInGoal(side, event.shirt))
    if number.isSome: say(number.get, name) else: none(Comment)
  of shotTaken: contest.commentOnShot(event)
  of ownGoalNear: say(event.numberOfOwnGoal, name, contest.nameOf(side, event.other))
  of goalScored: say(event.numberOfGoal(random), team, contest.nameOf(side.other, event.shirt))
  of goalDisallowed: say(if event.restart in penalties: penaltyAgain else: disallowed)
  of shotMissed: say(event.numberOfMiss(random), contest.nameOf(side.other, event.shirt))
  of shotSaved: say(event.numberOfSave(random), name)
  of foulCommitted: contest.commentOnFoul(event, random)
  of cardShown: say(cardFirst + ord(event.card), name)
  of playerInjured: say(injuryFirst + ord(event.gravity), name)
  of teamChanged:
    say(event.numberOfChange, team, contest.listPlayers(side, event.coming),
        contest.listPlayers(side, event.leaving))
  of halfEnded: announce(halfTime)
  of matchEnded: announce(fullTime)
  of normalTimeEnded: announce(normalTime)
  of extraHalfEnded: announce(extraHalfTime)
  of shootoutBegun: announce(shootoutStarts)
  of wonByAwayGoals: say(winByAwayGoals, team)
  of wonByPenalties: say(winShootout, team)
  of wonBySuddenDeath: say(winSuddenDeath, team)

# --- Noises ---

func noisesOn*(comment: Comment): seq[Noise] =
  ## What the crowd and the referee do with a comment, as in version 96/97. Two kinds of goals are
  ## newer than that.
  case comment.number
  of 0 .. goalAgain: @[cheerNoise, shortWhistle] # a part of the match begins
  of setPieceGivenFirst .. setPieceGivenFirst + otherSetPieces, penaltyShot .. shootsRebound,
      plainGoal .. emphaticGoal, plainSaved .. penaltySaved: @[cheerNoise]
  of setPieceDeniedFirst .. setPieceDeniedFirst + otherSetPieces, disallowed .. penaltyAgain,
      cardFirst .. redComments.b: @[booNoise]
  of ownGoalLow .. mixUp, missFirst .. penaltyMissedWide: @[gaspNoise]
  of handballs .. hitsSomebody: @[longWhistle, booNoise]
  of halfTime, fullTime, normalTime, extraHalfTime: @[shortWhistle]
  else: @[]
