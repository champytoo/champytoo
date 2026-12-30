## What a computer manager wants from a match while it goes on, and how a team is changed for it.

import std/options
import ../[games, lists, teams]
import ../teams/[lineups, selection, squads]
import contests, matches

# --- Wishes ---
# What a computer manager wants from the match: by the score, the time and how good both teams are.

type
  Moment* = enum
    ## When a manager thinks about his team.
    beforeMatch, inFirstHalf, atHalfTime, afterBreak, inMiddle, nearEnd, beforeExtraTime,
    atExtraHalfTime, nearExtraEnd
  Standing = range[-3 .. 3] ## by how many goals a team leads
  Plan = array[Standing, int] ## how much it should attack; `desperate` is more than all out
  Window = object
    ## Some minutes in which a manager looks for a change, most of the time not from the first on.
    first, usualFirst, last: int
    moment: Moment

const
  desperate = 5
  plansAtHome: array[Moment, Plan] = [ # or on neutral ground; three goals behind come first
    [2, 2, 2, 2, 2, 2, 2], [2, 2, 2, 2, 2, 2, 2], [3, 2, 2, 2, 2, 2, 2], [3, 3, 2, 2, 2, 2, 2],
    [4, 3, 3, 3, 2, 2, 2], [5, 4, 4, 3, 1, 1, 2], [5, 4, 4, 3, 1, 1, 2], [5, 4, 4, 3, 1, 1, 2],
    [5, 4, 4, 3, 0, 0, 2]]
  plansAway: array[Moment, Plan] = [
    [2, 2, 2, 2, 2, 2, 2], [2, 2, 2, 2, 2, 2, 2], [3, 2, 2, 2, 2, 1, 2], [3, 3, 2, 1, 1, 0, 2],
    [4, 3, 3, 1, 1, 0, 1], [5, 4, 4, 1, 0, 1, 1], [5, 4, 4, 1, 0, 1, 1], [5, 4, 4, 1, 0, 0, 1],
    [5, 4, 4, 0, 0, 0, 1]]
  windows = [Window(first: 25, usualFirst: 30, last: 35, moment: inFirstHalf),
             Window(first: 50, usualFirst: 55, last: 60, moment: afterBreak),
             Window(first: 61, usualFirst: 70, last: 75, moment: inMiddle),
             Window(first: 76, usualFirst: 85, last: 90, moment: nearEnd),
             Window(first: 110, usualFirst: 115, last: 120, moment: nearExtraEnd)]
  hopelessDeficit = 4
  homeAdvantage = 30
  strongImportance = 10
  muchWeaker = -20
  usualWait = 30 ## minutes for a goal of the opponent

func findMoment(minute: int; isPatient: bool): Option[Moment] =
  ## Is it time to think about a change?
  for window in windows:
    if minute in (if isPatient: window.usualFirst else: window.first) .. window.last:
      return some(window.moment)
  none(Moment)

func findStanding(contest: Contest; side: MatchSide): int =
  ## By how many goals a team leads in all, where those away from home decide a second leg.
  template teams: untyped = contest.match.teams
  var lead = teams[homeSide].goalsInTie - teams[awaySide].goalsInTie
  if contest.match.rules.isSecondLeg and lead == 0:
    lead = cmp(teams[homeSide].firstLegGoals, teams[awaySide].goals)
  if side == homeSide: lead else: -lead

func findLevel(contest: Contest; side: MatchSide): int =
  ## How good a team is taken to be, with those who play if they are known.
  let known = contest.team(side).standing
  if known != 0: known else: contest.clubOf(side).standing

func isHopeless(contest: Contest; deficit, strength: int): bool =
  ## Is a team so far behind that it only wants to avoid worse?
  let patience = strength div 13 + 10
  deficit >= hopelessDeficit and
    deficit <= contest.match.minute div (if patience == 0: 1 else: patience)

func isForTable(contest: Contest): bool =
  ## Do the teams play for points in a table?
  contest.match.rules.isInGroups and contest.competition.groups > 0

func findPlan(contest: Contest; side: MatchSide; moment: Moment; lead: int): int =
  ## How much a team should attack by the book.
  let time = if contest.match.rules.isSecondLeg: max(moment, afterBreak) else: moment
  (if contest.isAtHome(side.other): plansAway else: plansAtHome)[time][Standing(clamp(lead, -3, 3))]

func findWish*(contest: Contest; side: MatchSide; moment: Moment): Wish =
  ## What a computer manager wants from the match now.
  let lead = contest.findStanding(side)
  let opponentLevel = contest.findLevel(side.other)
  let difference = contest.findLevel(side) - opponentLevel
  if contest.isHopeless(-lead, difference): return defendAllOut
  let strength = min((if side == homeSide: homeAdvantage else: 0) + difference,
                     100 - 120 * opponentLevel div 200)
  var plan = contest.findPlan(side, moment, lead)
  if plan == desperate:
    let givesUp = contest.isForTable and
      contest.team(side).importance < strongImportance and strength <= muchWeaker
    plan = ord(if givesUp: defend else: attackAllOut)
  let conceded = contest.team(side.other).goals
  let wait = if conceded == 0: usualWait
             else: clamp(contest.match.minute div conceded, usualWait div 2, usualWait)
  let share = strength div (if contest.clubOf(side).isNational: 20 else: 40)
  # With the usual wait the first and the last number cancel out. With half of it 4 are missing.
  let wish = defendAllOut.after(clamp(4 * wait div 15 + plan + share - 8, 0, ord(attackAllOut)))
  let isOneUp = contest.team(side).sentOffCount < contest.team(side.other).sentOffCount
  if isOneUp: max(wish, play) else: wish

# --- Substitutions ---
# Players who come on and go off during a match.

func isReplaceable(appearance: Appearance): bool =
  ## Is he on the pitch, or does he lie there injured?
  appearance.isOnPitch or appearance.status == injured

func sortOut*(team: MatchTeam; number, other: int): Option[tuple[coming, leaving: int]] =
  ## Which one of two shirts comes on for the other, in whatever order they are given.
  template appearances: untyped = team.appearances
  if appearances[number].status == onBench and appearances[other].isReplaceable:
    some((number, other))
  elif appearances[other].status == onBench and appearances[number].isReplaceable:
    some((other, number))
  else: none(tuple[coming, leaving: int])

func canSubstitute*(team: MatchTeam; competition: Competition): bool =
  ## May the team still bring somebody on?
  team.substitutions < competition.mostSubstitutions

func bringOn(team: var MatchTeam; shirt, minute: int) =
  team.appearances[shirt].status = cameOn
  team.appearances[shirt].minuteOn = minute
  inc team.substitutions

func takeOff(team: var MatchTeam; shirt, minute: int) =
  let wasInjured = team.appearances[shirt].status == injured
  team.appearances[shirt].status = if wasInjured: carriedOff else: replaced
  team.appearances[shirt].minuteOff = minute
  inc team.replacedCount

func substitute*(match: var Match; side: MatchSide; club: var Club; coming, leaving: int) =
  ## Bring one shirt on for another, who leaves him his place.
  match.teams[side].bringOn(coming, match.minuteToNote)
  match.teams[side].takeOff(leaving, match.minuteToNote)
  club.swapPlaces(coming, leaving)

# --- Changes ---
# When a computer manager changes his team during a match, and how.

func follow(contest: var Contest; side: MatchSide; chosen: Club; event: var Event) =
  ## Bring on and take off who has to, for the team that was chosen. Everybody keeps his shirt, but
  ## gets the place of the one that was chosen for him.
  let old = contest.clubOf(side)
  let minute = contest.match.minuteToNote
  contest.clubOf(side) = chosen
  for id in old.squadPlayers:
    let number = contest.game.players[id].matchShirt
    if number == 0: continue
    template appearance: untyped = contest.team(side).appearances[number]
    let shirt = chosen.findShirt(id)
    if shirt.isSome:
      contest.clubOf(side).shirts[number] = chosen.shirts[shirt.get]
      if appearance.status == onBench and shirt.get <= lineupSize:
        contest.team(side).bringOn(number, minute)
        event.coming.add number
    else:
      contest.clubOf(side).shirts[number] = old.shirts[number]
      contest.clubOf(side).shirts[number].wearer = some(id)
      if appearance.isReplaceable:
        contest.team(side).takeOff(number, minute)
        event.leaving.add number

proc changeTeam(contest: var Contest; side: MatchSide; wish: Wish) =
  ## Choose the team anew for what its manager wants.
  let formation = contest.clubOf(side).currentFormation
  let order = Order(club: contest.team(side).club.get, side: side, wish: wish, isDuringMatch: true)
  var event = Event(kind: teamChanged, side: side)
  contest.follow(side, contest.game.chooseTeam(contest.match, order, contest.random,
                                               contest.kept), event)
  event.change = case cmp(contest.clubOf(side).currentFormation, formation)
                 of low(int) .. -1: moreDefensive
                 of 0: sameFormation
                 of 1 .. high(int): moreAttacking
  if event.coming.len > 0 or event.change != sameFormation: contest.report(event)
  contest.nameDuties(side)
  contest.judgeChange(side)
  contest.clubOf(side).lastWish = ord(wish)

proc react*(contest: var Contest; side: MatchSide; moment: Moment) =
  ## Let a computer manager change his team if he wants something else than before.
  if contest.isLedByHuman(side): return
  let wish = contest.findWish(side, moment)
  if ord(wish) != contest.clubOf(side).lastWish: contest.changeTeam(side, wish)

proc rearrange*(contest: var Contest; side: MatchSide) =
  ## Let a computer manager change his team because somebody is missing or a goal fell.
  if not contest.isLedByHuman(side):
    contest.changeTeam(side, defendAllOut.after(contest.clubOf(side).lastWish))

proc replaceMan*(contest: var Contest; side: MatchSide) =
  ## Somebody cannot go on. Whoever leads the team changes it.
  if contest.isLedByHuman(side): contest.stage.askForChange(contest, side)
  else: contest.rearrange(side)

proc thinkAhead*(contest: var Contest) =
  ## A new minute has begun: perhaps it is time for a change.
  const impatience = 5
  for side in MatchSide:
    if contest.isLedByHuman(side): continue
    let isPatient = not contest.random.isOneIn(impatience)
    let moment = findMoment(contest.match.minute, isPatient)
    if moment.isSome: contest.react(side, moment.get)
