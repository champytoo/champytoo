## Who gets to the ball, how strong he is there, what it costs him, and what is counted of it.

import std/options
import ../[bugs, players]
import ../players/skills
import contests, pitch

type
  Call* = object
    ## Somebody is wanted for a task.
    side*: MatchSide
    zone*, start*: Zone ## where the ball is, and where it came from
    task*: Task
    known*: Option[int] ## the shirt of the man, if he has the ball already
    excluded*: Option[int] ## the shirt of one who cannot be it
    restart*: Restart
  Duelist* = object
    shirt*: Option[int]
    strength*: int
  Search = object
    ## How to find the man for a task.
    task: Task ## what he has to be good at
    known: Option[int]
    isSetPiece: bool
    isForTaker: bool ## of a corner or a free kick, when he who should take it is not there

const
  leastPresence = 125 ## somebody has to be nearer than this
  setPieces* = {freeKick, freeKickNearGoal, cornerKick}
  receivers = {receivePass, runForPass, receiveHighBall, receiveHeader, runForHeader,
               receiveFlickOn}
  receiversOpponents = {interceptPass, followRun, clearHighBall, interceptHeader,
                        followRunForHeader, clearFlickOn}
  # A goalkeeper does not run around with the others.
  goalkeeperTasks = {givePass, stopPass, interceptPass, playIntoSpace, stopPlayIntoSpace, followRun,
                     giveHighBall, stopHighBall, clearHighBall, headToFeet, stopHeader,
                     interceptHeader, headIntoSpace, stopHeadIntoSpace, followRunForHeader,
                     flickBallOn, stopFlickOn, clearFlickOn, stopDribble, blockShot, takeCorner,
                     keepGoal}
  headerDuels = {receiveHighBall, clearHighBall}
  crowding = 8000 ## at a set piece everybody waits for the ball
  evenStrength: array[Third, int] = [85, 80, 35] ## of the line of a team in each third

func findSetPieceTaker(contest: Contest; call: Call): Option[int] =
  ## Who takes a corner, or a free kick from where one is like it.
  template club: untyped = contest.clubOf(call.side)
  let shirt = case call.restart
              of cornerKick: club.corners
              of freeKickNearGoal: (if call.zone.isCentral: club.freeKicks else: club.corners)
              else: 0
  if contest.isOnPitch(call.side, shirt): some(shirt) else: none(int)

func plan(contest: Contest; call: Call): Search =
  ## How to look for the man.
  result = Search(task: call.task, known: call.known, isSetPiece: call.restart in setPieces)
  if result.isSetPiece and call.task in {giveHighBall, shoot}:
    result.task = if call.task == shoot: takeFreeKick else: takeCorner
    result.known = contest.findSetPieceTaker(call)
    result.isSetPiece = result.known.isNone
    result.isForTaker = result.known.isNone

func findBonus(contest: Contest; call: Call; isSetPiece: bool): int =
  ## What helps everybody to be there: a set piece, and the pressure in front of the goal.
  let waits = isSetPiece and call.task in receivers + receiversOpponents
  (if waits: crowding else: 0) +
    contest.match.pressure * (150 - distance(call.start, call.zone)) * 5

func canJoin(contest: Contest; call: Call; shirt: int; isSetPiece: bool): bool =
  ## Has a goalkeeper anything to do with this? Everybody else has.
  not contest.isInGoal(call.side, shirt) or
    (if isSetPiece: awaitSetPiece else: call.task) in goalkeeperTasks

func findPresence(contest: var Contest; call: Call; shirt, bonus: int): int =
  ## How likely a man is where the ball is. If he runs around it depends on how well he reads the
  ## game, and on whether he still can.
  template player: untyped = contest.wearerOf(call.side, shirt)
  let spot = contest.clubOf(call.side).shirts[shirt]
  let leansLeft = leaningLeft in contest.kept
  let (staying, running) = (presence(spot.place, call.zone, leansLeft),
                            presence(spot.run, call.zone, leansLeft))
  let runs = staying != running
  var nearest = staying
  if runs:
    let sense = player.attributes[positioning] + player.attributes[offTheBall]
    let isRight = contest.random.upTo(80) < sense and
      contest.random.upTo(5 * mostCondition div 4) < player.condition
    nearest = if isRight: max(staying, running) else: min(staying, running)
  result = nearest * player.condition div mostCondition + bonus
  if call.task in headerDuels and (runs or headersOnTheRun notin contest.kept):
    result = player.attributes[heading] * result div 10

proc findNearest(contest: var Contest; call: Call; search: Search): Option[int] =
  ## The shirt of the man who gets there first.
  let bonus = contest.findBonus(call, search.isSetPiece)
  var most = if search.task == takeCorner: low(int) else: leastPresence
  result = none(int)
  for shirt in contest.shirtsOnPitch(call.side):
    if some(shirt) == call.excluded or not contest.canJoin(call, shirt, search.isSetPiece): continue
    let value =
      if search.isForTaker:
        contest.skills[call.side][shirt][if search.task == takeCorner: awaitSetPiece
                                         else: takeFreeKick]
      else: contest.random.upTo(contest.findPresence(call, shirt, bonus))
    if value > most: (result, most) = (some(shirt), value)

proc tire(contest: var Contest; side: MatchSide; shirt: int; task: Task) =
  ## Take from a player's condition what a task costs him, more after many games.
  const
    manyGames = 40
    (exhausted, wholeCost) = (5000, 2000) ## a cost of 2000 would leave him in this condition
  let spot = contest.clubOf(side).shirts[shirt]
  template player: untyped = contest.wearerOf(side, shirt)
  # The original takes the limit for what comes with the years.
  let limit = if staminaByExperience in contest.kept: experienceLimit
              else: stamina.ageLimit
  let endurance = min(player.attributes[stamina], contest.limitOf(player, limit))
  let games = player.domesticSeason.games + player.europeanSeason.games +
              player.nationalSeason.games
  let run = runLength(spot.place, spot.run, leaningLeft in contest.kept)
  let cost = (task.tiringOf + mostSkill - endurance + run div 5 +
              min(games, manyGames) div 4) * contest.team(side).effort div 100
  player.condition = (exhausted * cost + player.condition * (wholeCost - cost)) div wholeCost

proc findDuelist*(contest: var Contest; call: Call): Duelist =
  ## Who gets to the ball for a task, and how strong he is there. His team helps him or not.
  const (freshMinutes, freshSpread) = (10, 10)
  let search = contest.plan(call)
  result.shirt = if search.known.isSome and not search.isSetPiece: search.known
                 else: contest.findNearest(call, search)
  if result.shirt.isNone: return
  let shirt = result.shirt.get
  let third = call.zone.third
  let line = contest.team(call.side).lineStrengths[third]
  result.strength = contest.skills[call.side][shirt][search.task] * line div
    ((line + evenStrength[third]) div 2) * contest.team(call.side).effort div 100
  let isWarm = contest.random.below(freshSpread) + freshMinutes <=
    contest.match.minutesPlayed(contest.team(call.side).appearances[shirt])
  if isWarm: contest.tire(call.side, shirt, search.task)

func deedOf(task: Task; isChance: bool): Deed =
  ## What to count a task as.
  case task
  of givePass, playIntoSpace, giveHighBall: (if isChance: keyPasses else: passes)
  of stopPass, stopPlayIntoSpace, stopHighBall, interceptPass, followRun, stopDribble, blockShot:
    (if isChance: keyTackles else: tackles)
  of headToFeet, headIntoSpace: (if isChance: keyHeaders else: headers)
  of stopHeader, stopHeadIntoSpace, clearHighBall, clearFlickOn:
    (if isChance: keyClearances else: clearances)
  of receivePass, runForPass, receiveHighBall, receiveHeader, interceptHeader, runForHeader,
     followRunForHeader, flickBallOn, stopFlickOn, receiveFlickOn, dribblePast, shoot,
     awaitSetPiece, takeCorner, takeFreeKick, takePenalty, keepGoal, openUp, surprise, headAtGoal:
    otherWork

proc countFailure*(contest: var Contest; side: MatchSide; shirt: Option[int]; task: Task;
                   isChance: bool) =
  ## Count that somebody tried something in vain, but for a dribble.
  if shirt.isSome and task != dribblePast:
    inc contest.team(side).appearances[shirt.get].tallies[task.deedOf(isChance)].tried

func isCredited(contest: var Contest; side: MatchSide; shirt: int): bool =
  ## Does a midfielder get something extra for his work? Those before and behind them less often.
  case lineOf(contest.clubOf(side).shirts[shirt].place)
  of 4: not contest.random.isOneIn(4)
  of 3, 5: not contest.random.isOneIn(2) and not contest.random.isOneIn(4)
  of 0, 1, 2, 6: false

func count(tally: var Tally) =
  inc tally.tried
  inc tally.done

proc countSuccess*(contest: var Contest; side: MatchSide; shirt: Option[int]; task: Task;
                   isChance: bool) =
  ## Count that somebody did something well.
  if shirt.isNone: return
  template appearance: untyped = contest.team(side).appearances[shirt.get]
  if task == dribblePast:
    inc appearance.dribbles
    return
  let deed = task.deedOf(isChance)
  count(appearance.tallies[deed])
  if deed in {passes, tackles} and contest.isCredited(side, shirt.get):
    count(appearance.tallies[otherWork])
