## Fouls, cards and injuries during a match.

import std/options
import ../players
import ../players/bans
import contests, match_plans, pitch

type
  Tackle* = object
    ## Two meet at the ball.
    side*: MatchSide ## the one with the ball
    shirt*: int ## of its man
    opponent*: int ## the shirt of the other side's man
    task*: Task ## of the one with the ball
    zone*, start*: Zone ## where the ball is, and where it came from
  Situation = object
    ## What a foul would mean.
    isPenalty: bool
    isLastMan: bool ## nobody but him could prevent a goal
    isInAir: bool

const
  headers = {receiveHighBall, clearHighBall, headToFeet, stopHeader, headIntoSpace,
             stopHeadIntoSpace, flickBallOn, stopFlickOn, receiveFlickOn, clearFlickOn}
  challenges = {receivePass, runForPass, receiveHighBall, receiveHeader, runForHeader,
                receiveFlickOn, dribblePast}
  injuringFouls = {plainFoul, badFoul, violence}
  beforeTheGoal = {Zone(18), Zone(19), Zone(22), Zone(23)}
  beforeTheArea = {Zone(14), Zone(15)}

func isFromSide(zone: Zone): bool = zone == ownGoal or not zone.isCentral

func judgeSituation(contest: var Contest; tackle: Tackle): Situation =
  ## What a foul would mean here. In front of the goal it is a penalty unless the defense is lucky.
  template random: untyped = contest.random
  let isGoalkeeper = contest.isInGoal(tackle.side.other, tackle.opponent)
  result.isInAir = tackle.task in headers
  if tackle.zone in inFrontOfGoal and
      (tackle.start.isFromSide or random.isOneIn(10) or isGoalkeeper):
    result.isPenalty = true
    result.isLastMan = isGoalkeeper and not random.isOneIn(2) or random.isOneIn(5)
  elif (tackle.zone in beforeTheArea and random.isOneIn(10) or
        tackle.zone in beforeTheGoal) and not tackle.start.isFromSide and
      (tackle.task in challenges or isGoalkeeper):
    result.isLastMan = true
    let isLucky = (not isGoalkeeper or random.isOneIn(5)) and not random.isOneIn(8)
    result.isPenalty = not isLucky and tackle.zone >= Zone(22)

func isCareful(contest: Contest; tackle: Tackle; situation: Situation): bool =
  ## Has the opponent a reason to hold back? He has with a yellow card, if he is about to miss a
  ## match of such a competition, or if a foul would cost too much.
  let side = tackle.side.other
  let kind = contest.game.competitions[contest.match.competition.get].banKind
  # The original looks for the wearer among those of the last rating, and takes the first of all
  # players before it.
  let wearer = if foulsForOther in contest.mistakes:
                 some(contest.team(side).appearances[tackle.opponent].wearer.get(PlayerId(0)))
               else: contest.clubOf(side).shirts[tackle.opponent].wearer
  template isBanned: bool =
    contest.match.competition.get notin contest.game.friendlies and
      contest.game.players[wearer.get].bans[kind].state(contest.game.today.get) != notBanned
  contest.team(side).appearances[tackle.opponent].yellowCards > 0 or
    situation.isPenalty or situation.isLastMan or isBanned

func findFoul(contest: var Contest; tackle: Tackle; situation: Situation): Foul =
  ## Does the opponent foul the man with the ball? Those with a mean streak do more often, and most
  ## of all somebody who was fouled badly by the same man.
  let side = tackle.side.other
  let dirtiness = contest.wearerOf(side, tackle.opponent).attributes[dirtiness]
  let ease = if tackle.task == dribblePast: 3 else: 1
  let isCareful = contest.isCareful(tackle, situation)
  proc isDrawn(random: var Random; least, step, limit: int): bool =
    random.upTo(least - step * dirtiness) div ease <= limit
  template random: untyped = contest.random
  let isHarmless = not situation.isPenalty and not situation.isLastMan
  let badLimit = if isCareful: 0 else: 1
  let hasGrudge = contest.team(side).appearances[tackle.opponent].fouledBy == tackle.shirt
  if isHarmless and hasGrudge and random.isDrawn(2300, 90, badLimit):
    return random.pick(badFoul .. violence)
  if isHarmless and random.isDrawn(2300, 90, badLimit):
    return random.pick(plainFoul .. badFoul)
  if random.isDrawn(1150, 40, if isCareful: 0 else: 30): return plainFoul
  let isGoalkeeper = contest.isInGoal(side, tackle.opponent)
  if not (situation.isPenalty and isGoalkeeper) and
      random.isDrawn(950, 20, if isCareful: 0 else: 2): return handball
  noFoul

func isUnlucky(contest: var Contest; tackle: Tackle; limit: int): bool =
  ## Does the man with the ball hurt himself? Some do more often than others.
  template player: untyped = contest.wearerOf(tackle.side, tackle.shirt)
  player.daysInjured == 0 and
    contest.random.upTo(1000 - 40 * player.attributes[injuryProneness]) <= limit

proc hurt(contest: var Contest; side: MatchSide; shirt: int; isHead: bool) =
  ## Somebody is injured. He may go on, but it costs him strength.
  const (shortInjury, seriousInjury, longInjury) = (4, 8, 15) # days
  let id = contest.clubOf(side).shirts[shirt].wearer.get
  template player: untyped = contest.game.players[id]
  contest.stage.injure(contest, id, isHead)
  let days = player.daysInjured
  let gravity = if days < shortInjury: runsItOff
                elif days < seriousInjury: struggles
                elif days < longInjury: goesOff
                else: carriedAway
  contest.report(Event(kind: playerInjured, side: side, shirt: shirt, gravity: gravity))
  case gravity
  of runsItOff: player.condition -= contest.random.upTo(500 * days)
  of struggles: player.condition -= contest.random.upTo(750 * days)
  of goesOff, carriedAway:
    contest.team(side).appearances[shirt].status = injured
    contest.team(side).appearances[shirt].minuteOff = contest.match.minuteToNote
    contest.noteIncident(side, shirt, injury)
  if player.daysInjured >= shortInjury or not contest.isLedByHuman(side):
    contest.replaceMan(side)
  contest.match.injuryTime += contest.random.below(2) + 1

proc showCard(contest: var Contest; side: MatchSide; shirt: int; card: Card) =
  contest.report(Event(kind: cardShown, side: side, shirt: shirt, card: card))

proc sendOff(contest: var Contest; side: MatchSide; shirt, points: int) =
  ## Send somebody off, and remember for how much the association will ban him.
  template appearance: untyped = contest.team(side).appearances[shirt]
  appearance.redCard = points
  appearance.status = sentOff
  appearance.minuteOff = contest.match.minuteToNote
  inc contest.team(side).sentOffCount
  contest.noteIncident(side, shirt, dismissal)
  contest.replaceMan(side)

proc book(contest: var Contest; side: MatchSide; shirt, points: int) =
  ## Show somebody the yellow card, or the red one if it is his second.
  template appearance: untyped = contest.team(side).appearances[shirt]
  appearance.disciplinePoints += points
  inc appearance.yellowCards
  if appearance.yellowCards == 2:
    contest.showCard(side, shirt, secondYellowCard)
    contest.showCard(side, shirt, redCard)
    contest.sendOff(side, shirt, 1)
  else: contest.showCard(side, shirt, yellowCard)

proc warn(contest: var Contest; side: MatchSide; shirt: int) =
  ## Everybody has some fouls free, but nobody knows how many.
  template appearance: untyped = contest.team(side).appearances[shirt]
  inc appearance.foulsSinceCard
  if appearance.foulsSinceCard < contest.random.below(4):
    contest.showCard(side, shirt, noCard)
  else:
    appearance.foulsSinceCard = 0
    contest.book(side, shirt, 3)

proc punish(contest: var Contest; side: MatchSide; shirt: int; foul: Foul; isLastMan: bool) =
  ## The referee decides on a card.
  template random: untyped = contest.random
  if isLastMan and random.below(10) >= 3:
    contest.showCard(side, shirt, if foul == handball: redForHandball else: redForFoul)
    contest.sendOff(side, shirt, 1)
  elif foul in {handball, plainFoul} and random.isOneIn(3) or
      foul == dissent and not random.isOneIn(10): contest.warn(side, shirt)
  elif foul == dissent or foul == badFoul and not random.isOneIn(10): contest.book(side, shirt, 4)
  elif foul in {badFoul, violence}:
    let points = if foul == badFoul or not random.isOneIn(5): 3 else: random.below(4) + 3
    contest.showCard(side, shirt, redCard)
    contest.sendOff(side, shirt, points)

func findRestart(contest: var Contest; zone: Zone; isPenalty: bool): Restart =
  ## What a foul gives. Somebody can shoot with a free kick near the goal. The original is wrong by
  ## one zone, and has those at the left.
  let nearGoal = if oneSidedFreeKicks in contest.mistakes: {Zone(18), Zone(21), Zone(22)}
                 else: beforeTheGoal
  if isPenalty: penaltyKick
  elif zone in nearGoal and contest.random.isOneIn(2): freeKickNearGoal
  else: freeKick

proc giveFoul(contest: var Contest; tackle: Tackle; foul: Foul; situation: Situation;
              given: Restart) =
  ## The referee has seen the foul.
  let side = tackle.side.other
  if given != penaltyKick: inc contest.team(tackle.side).freeKicks
  contest.report(Event(kind: setPieceGiven, side: tackle.side, given: given))
  let blamed = if foulsForOther in contest.mistakes: tackle.side else: side
  contest.team(blamed).appearances[tackle.opponent].tallies[tackles].tried += 2
  contest.punish(side, tackle.opponent, foul, situation.isLastMan)

proc checkFoul*(contest: var Contest; tackle: Tackle): Restart =
  ## Does the man with the ball get hurt or fouled? Returns how play goes on: `playOn` without a
  ## foul, `ballLost` after one that the referee did not see.
  let situation = contest.judgeSituation(tackle)
  let foul = contest.findFoul(tackle, situation)
  if foul == noFoul:
    if contest.isUnlucky(tackle, 0) and contest.random.isOneIn(55):
      contest.hurt(tackle.side, tackle.shirt, situation.isInAir)
    return playOn
  contest.report(Event(kind: foulCommitted, side: tackle.side.other, shirt: tackle.opponent,
                       other: tackle.shirt, foul: foul, isPenalty: situation.isPenalty,
                       isLastMan: situation.isLastMan, isInAir: situation.isInAir))
  result = contest.findRestart(tackle.zone, situation.isPenalty)
  let isSeen = not contest.random.isOneIn(4)
  if isSeen: contest.giveFoul(tackle, foul, situation, result)
  else:
    contest.report(Event(kind: setPieceDenied, side: tackle.side, given: result))
    result = ballLost
  if foul in injuringFouls and contest.isUnlucky(tackle, if isSeen: 10 else: 0) and
      (isSeen or contest.random.isOneIn(5)):
    contest.hurt(tackle.side, tackle.shirt, situation.isInAir)
  if foul in {badFoul, violence}:
    contest.team(tackle.side).appearances[tackle.shirt].fouledBy = tackle.opponent
