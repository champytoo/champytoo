## How well everybody can play today. It is mostly luck, but the steady, the happy and those who
## feel at home have more of it.

import std/[math, options]
import ../teams
import ../players/skills
import contests

const
  mostStress = 20
  tense = 15 ## from here on nerves count besides the morale
  middlingMorale = 10
  bestLuck = (club: 20, country: 30)
  luckyHere = (club: 10, country: 12) ## how much less luck it takes where no league is played
  leadingInfluence = 10 ## what a player has to have more than to steady the others

func findNerve(contest: Contest; side: MatchSide; player: Player): int =
  ## How ready a player is, from 1 to 20: his morale, and in great matches how he bears them. They
  ## are harder for those who are new in the team.
  let stress = min((100 - player.settled) div 10 + contest.team(side).importance, mostStress)
  if stress < tense: player.morale
  else: (player.attributes[bigOccasion] * (3 * stress + 20) + player.morale * (80 - 3 * stress)) div
        100

func findStrangeness(player: Player; club: Club): int =
  ## How far a player is from being used to a team.
  let familiar = if club.isNational: player.nationalAdaptation else: player.clubAdaptation
  100 * floorMod(familiar - club.personality, personalities) div (personalities - 1)

func drawLevel(contest: var Contest; side: MatchSide; player: Player; leader: int): int =
  ## What a player can do today. `leader` is how much the most influential teammate helps.
  template club: untyped = contest.clubOf(side)
  let isPlayed = contest.game.isPlayed(contest.team(side).club.get)
  let nerve = contest.findNerve(side, player)
  let (most, less) = if club.isNational: (bestLuck.country, luckyHere.country)
                     else: (bestLuck.club, luckyHere.club)
  let trouble = contest.random.below(if isPlayed: most else: most - less)
  let steadiness = (nerve - middlingMorale) div 3 + player.attributes[consistency] +
                   contest.random.upTo(leader)
  result = player.ability
  if clamp(steadiness, 1, mostSkill) < trouble:
    result -= contest.random.upTo(100 - (if isPlayed: 1 else: 4) * nerve)
  else:
    let share = contest.random.below(5) + 1
    result += contest.random.upTo(share * (nerve - middlingMorale))
  result -= (if player.isMadeUp: contest.random.below(50) else: player.findStrangeness(club))
  result = min(result, player.potential)

func findDayLevels*(contest: var Contest; side: MatchSide) =
  ## Work it out for everybody in the team, and see whether somebody is in goal. A leader steadies
  ## himself and those whose shirts have higher numbers.
  contest.team(side).hasGoalkeeper = false
  var leader = 0
  for shirt in 1 .. contest.lastShirt:
    if contest.isInGoal(side, shirt): contest.team(side).hasGoalkeeper = true
    if contest.clubOf(side).shirts[shirt].wearer.isNone: continue
    template player: untyped = contest.wearerOf(side, shirt)
    leader = max(leader, player.attributes[influence] - leadingInfluence)
    contest.team(side).appearances[shirt].ownLevel = contest.drawLevel(side, player, leader)
