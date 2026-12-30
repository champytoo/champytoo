## What the man on the ball does with it: where he plays it to and how, or whether he keeps it or
## shoots, and whether that makes a chance.

import std/options
import ../teams
import contests, pitch

type
  Ball* = object
    ## Where the ball is and who has it, from one passage of play to the next.
    side*: MatchSide ## who has it
    zone*, opponentZone*: Zone ## the same place, as each side sees it
    start*: Zone ## where it came from
    holder*: Option[int] ## the shirt of the man who has it
    passer*: Option[int] ## that of the one who had it before
    marker*: Option[int] ## that of the last opponent who went for it where it came down
    isMarkerInGoal*: bool ## he was the goalkeeper, when somebody last looked
    delivery*: Delivery
    target*: Zone ## of the delivery
    chance*: Chance
    restart*: Restart ## how play goes on
    impetus*: int ## what the last duel adds to the next
  Idea = enum
    ## What comes to the mind of the man on the ball.
    toDribble, toOpenUp, toSurprise, toPlayOn

const
  behindTheWings = Zone(17) .. Zone(20)
  openPlay* = {playOn, ballLost}

func isHeader(delivery: Delivery): bool = delivery in {headerToFeet, headerIntoSpace, flickOn}

func chooseDelivery(contest: var Contest; ball: Ball): Delivery =
  ## How the ball goes on, as the style of the team likes it. What comes in the air is headed.
  let isInAir = ball.restart in openPlay and ball.delivery in {highBall, flickOn}
  let (short, forward, lofted) = if isInAir: (headerToFeet, headerIntoSpace, flickOn)
                               else: (passToFeet, passIntoSpace, highBall)
  template random: untyped = contest.random
  # The last test was surely meant for `longBallStyle`. It stays, because nobody
  # would play that style otherwise: with 90% of the balls in the air, even the team that suits it
  # best got 1.43 points per match. It had 1.50 with the other styles, and 1.56 with this even mix.
  let style = contest.clubOf(ball.side).currentStyle
  if style == purePassing and not random.isOneIn(7): short
  elif style == passingStyle and not random.isOneIn(4): random.pick(short .. forward)
  elif style == directStyle and not random.isOneIn(4): random.pick(forward .. lofted)
  elif style == passingStyle and not random.isOneIn(7): lofted
  else: random.pick(short .. lofted)

func chooseColumn(contest: var Contest; column: int): int =
  ## One not far from here.
  let right = contest.random.below(2)
  clamp(column + right - contest.random.below(2), 0, rowLength - 1)

func chooseTarget(contest: var Contest; zone: Zone; isHeader: bool): Zone =
  ## Where the ball goes in open play: never back, and a header not far.
  const longestPass = 3 ## rows
  if zone.third == lastThird: return zoneAt(lastRow, contest.random.below(2) + 1)
  result = zone
  while result == zone or not isHeader and result.row - zone.row > longestPass:
    let column = contest.chooseColumn(zone.column)
    let row = if isHeader: min(lastRow, zone.row + contest.random.below(2))
              else: max(zone.row, contest.random.below(lastRow + 1))
    result = zoneAt(row, column)

func playSetPiece(contest: var Contest; zone: Zone): Zone =
  ## Where a corner or a free kick goes: to the middle, and not too far.
  const longestKick = 3 ## rows
  if zone in inFrontOfGoal: return zoneAt(lastRow, contest.random.below(2) + 1)
  result = zone
  while result == zone or result.row - zone.row > longestKick:
    let column = contest.random.below(2) + 1
    result = zoneAt(max(zone.row, contest.random.below(lastRow + 1)), column)

func choosePass*(contest: var Contest; ball: var Ball) =
  ## Where the ball goes next, and how.
  if ball.restart in {freeKick, freeKickNearGoal, cornerKick}:
    ball.delivery = highBall
    ball.target = contest.playSetPiece(ball.zone)
  else:
    ball.delivery = contest.chooseDelivery(ball)
    if ball.zone == ownGoal:
      let column = contest.random.below(rowLength)
      ball.target = zoneAt(contest.random.below(2) + 2, column)
      ball.delivery = highBall
    else: ball.target = contest.chooseTarget(ball.zone, ball.delivery.isHeader)

func findIdea(contest: var Contest; ball: Ball; player: Player): Idea =
  ## What the player thinks of, if anything. Ideas come easier late in a match, and harder against
  ## teams from other countries.
  template random: untyped = contest.random
  result = toDribble
  var best = random.below(player.attributes[dribbling] + 5)
  let vision = random.below(player.attributes[creativity] + 3)
  let opening = if ball.zone in behindTheWings: 4 * vision else: vision div 2
  if opening > best: (result, best) = (toOpenUp, opening)
  let surprise = random.below(player.attributes[flair] + 3)
  if surprise > best: (result, best) = (toSurprise, surprise)
  let strictness = case contest.competition.kind
    of league, domesticCup: 0
    of european, international: (if contest.clubOf(homeSide).isNational: 5 else: 3)
  if random.below(max(4, 22 - 3 * contest.match.minute div 10) + strictness) > best:
    result = toPlayOn

func isGoalEmpty(contest: Contest; ball: Ball): bool = contest.isGoalEmpty(ball.side.other)

func dribbleTo(contest: var Contest; zone: Zone): Zone =
  ## Where somebody gets to with the ball at his feet: forward, or in the last row to the middle.
  case zone
  of 0 .. 20:
    let ahead = zone + rowLength
    if zone mod rowLength == 1: Zone(ahead + contest.random.below(2)) # from the left
    elif zone mod rowLength == 0: Zone(ahead - 1 + contest.random.below(2)) # from the right
    else: Zone(ahead - 1 + contest.random.below(3))
  of 21, 22: Zone(zone + 1)
  of 23, 24: Zone(zone - 1)

func shoot(ball: var Ball; strength: var int; skill: int) =
  ball.delivery = shot
  strength = skill

func tryFreeKick(contest: var Contest; ball: var Ball; skills: TaskSkills; strength: var int) =
  ## Shoot at the goal with a free kick from near it?
  let attempt = contest.random.upTo(skills[surprise])
  if contest.random.upTo(strength) < 3 * attempt or contest.isGoalEmpty(ball):
    ball.shoot(strength, skills[surprise])

func tryCross(contest: var Contest; ball: var Ball; skills: TaskSkills; strength: int) =
  ## Does a set piece make a chance?
  let attempt = contest.random.upTo(skills[openUp])
  let placing = contest.random.upTo(skills[awaitSetPiece])
  if contest.random.upTo(strength) div 2 < attempt + placing: ball.chance = goodChance

func trySurprise(contest: var Contest; ball: var Ball; skills: TaskSkills;
                 strength: var int): bool =
  ## Shoot from far? Returns whether he does.
  let usual = contest.random.upTo(strength)
  result = 2 * usual < contest.random.upTo(skills[surprise]) or contest.isGoalEmpty(ball)
  if result: ball.shoot(strength, skills[surprise])

func tryDribble(contest: var Contest; ball: var Ball; skills: TaskSkills;
                strength: var int): bool =
  ## Go past the opponent, easier the nearer the goal is? Returns whether he does.
  let usual = contest.random.upTo(strength)
  result = 3 * (lastRow + 1 - ball.zone.row) * usual < contest.random.upTo(skills[dribblePast])
  if not result: return
  ball.delivery = dribble
  strength = skills[dribblePast]
  ball.target = contest.dribbleTo(ball.zone)
  if ball.target in inFrontOfGoal:
    let finish = contest.random.upTo(skills[surprise])
    if contest.random.upTo(strength) < finish: ball.chance = goodChance

func tryKeyPass(contest: var Contest; ball: var Ball; skills: TaskSkills; strength: var int) =
  ## Open up the defense? It is harder than any other pass.
  let attempt = contest.random.upTo(skills[openUp])
  if contest.random.upTo(strength) < 2 * attempt: ball.chance = goodChance
  else: strength = strength div 2

func decide*(contest: var Contest; ball: var Ball; strength: var int) =
  ## Let the man on the ball do something else than he was about to, or make a chance of it. It
  ## changes how strong he is.
  ball.chance = noChance
  if ball.holder.isNone: return
  let shirt = ball.holder.get
  let idea = contest.findIdea(ball, contest.wearerOf(ball.side, shirt))
  template skills: untyped = contest.skills[ball.side][shirt]
  if ball.restart == freeKickNearGoal and ball.zone in shootingZones:
    contest.tryFreeKick(ball, skills, strength)
  elif ball.restart in {cornerKick, freeKickNearGoal} or
      ball.restart == freeKick and ball.zone.third == lastThird:
    contest.tryCross(ball, skills, strength)
  else:
    let isFree = ball.restart in openPlay
    if idea == toSurprise and isFree and ball.delivery <= highBall and
        (ball.zone in shootingZones or contest.isGoalEmpty(ball)) and
        contest.trySurprise(ball, skills, strength): return
    if idea == toDribble and isFree and contest.tryDribble(ball, skills, strength): return
    if idea == toOpenUp and ball.target in inFrontOfGoal:
      contest.tryKeyPass(ball, skills, strength)
