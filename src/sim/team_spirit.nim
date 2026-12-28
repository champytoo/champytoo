## How a team plays together: what its players make of each other, how strong it is in each part of
## the pitch, how hard it tries, and how much the crowd frightens it.

import std/options
import contests, pitch, skills, teams

const
  strengthOfOne = 20 ## what a man adds to his part of the pitch
  captainShare = 5 ## how much more than another he counts
  managerShare = 5
  usualSpirit = 10
  mostStrangeness = 21
  greatestSlump = 50 ## how far below his ability somebody can count as
  fullEffort = 100
  allFans = 100 ## percent

func isAtHome*(game: Game; team, ground: ClubId): bool =
  ## Is it the team's own ground, or one that it shares? A national team is at home in its country.
  template club: untyped = game.clubs[team]
  template owner: untyped = game.clubs[ground]
  if team == ground: true
  elif game.countryOf(team) == game.countryOf(ground) and club.town == owner.town and
      club.ground == owner.ground: true
  elif club.isNational:
    some(team) == game.countryOf(ground) or club.isUnder21 and club.nation == owner.nation
  else: false

func findShare(contest: Contest; side: MatchSide; player: Player; slump: int): int =
  ## What a teammate does for the spirit: experience, and knowing the others well.
  let id = contest.team(side).club.get
  let limit = contest.limitOf(player, experienceLimit)
  let basis =
    if contest.game.isNational(id) and contest.game.isPlayed(id):
      min((player.attributes[influence] + player.attributes[bigOccasion] + player.caps div 2) div 3,
          mostSkill)
    else:
      let strangeness = if contest.game.isFromElsewhere(id, player):
                          mostStrangeness - min(limit, player.attributes[adaptability])
                        else: 0
      (player.settled + 20 * player.attributes[influence]) div 25 - strangeness
  min(basis, limit) * (greatestSlump + slump)

type Spirit = object
  ## The sum of what everybody does for the others.
  shares: array[1 .. shirtCount, tuple[value, weight: int]]
  total: tuple[value, weight: int]

func addManager(contest: Contest; side: MatchSide; spirit: var Spirit) =
  ## A computer manager of a team in a league that is played adds something himself.
  template club: untyped = contest.clubOf(side)
  if club.manager.isSome and contest.game.isPlayed(contest.team(side).club.get) and
      not contest.isLedByHuman(side):
    spirit.total.value += contest.game.managers[club.manager.get].motivation div 2
    spirit.total.weight += managerShare

func findSpirit(contest: Contest; side: MatchSide): Spirit =
  for shirt in contest.shirtsOnPitch(side):
    template player: untyped = contest.wearerOf(side, shirt)
    let slump = clamp(contest.team(side).appearances[shirt].ownLevel - player.ability,
                      -greatestSlump, 0)
    let weight = if shirt == contest.clubOf(side).captain: captainShare else: 1
    let value = weight * contest.findShare(side, player, slump) div greatestSlump
    result.shares[shirt] = (value, weight)
    result.total.value += value
    result.total.weight += weight
  contest.addManager(side, result)

func addStrength(team: var MatchTeam; place: int) =
  ## Count a man for the part of the pitch where he plays; between two of them for both.
  func add(team: var MatchTeam; thirds: varargs[Third]) =
    for third in thirds: team.lineStrengths[third] += strengthOfOne div thirds.len
  if place == goalPlace: return
  case (place - 1) div lineWidth
  of 0, 1: team.add ownThird
  of 2: team.add ownThird, middleThird
  of 3: team.add middleThird
  of 4: team.add middleThird, lastThird
  else: team.add lastThird

func judgeTeam*(contest: var Contest; side: MatchSide) =
  ## Work out how strong a team is with those who play now, and how well each plays among them.
  let spirit = contest.findSpirit(side)
  template team: untyped = contest.team(side)
  team.lineStrengths = default(array[Third, int])
  var count, sum = 0
  for shirt in contest.shirtsOnPitch(side):
    inc count
    sum += contest.wearerOf(side, shirt).reputation
    team.addStrength(contest.clubOf(side).shirts[shirt].place)
    let weight = spirit.total.weight - spirit.shares[shirt].weight
    let others = if weight == 0: usualSpirit
                 else: (spirit.total.value - spirit.shares[shirt].value) div weight
    team.appearances[shirt].level = team.appearances[shirt].ownLevel + 3 * (others - usualSpirit)
  team.standing = if count > 0: sum div count else: 0

func findLead*(match: Match; side: MatchSide): int =
  ## By how many goals a team leads, with those of the first leg.
  const winners: array[MatchSide, set[Decision]] = [
    {homeByAwayGoals, homeByPenalties}, {awayByAwayGoals, awayByPenalties}]
  func count(match: Match; side: MatchSide): int =
    match.teams[side].goalsInTie + ord(match.decision in winners[side])
  match.count(side) - match.count(side.other)

func findEffort(contest: Contest; side: MatchSide): int =
  ## A team that leads against a weaker one takes it easy, the sooner the better its last matches.
  template team: untyped = contest.team(side)
  template opponent: untyped = contest.team(side.other)
  let lead = contest.match.findLead(side)
  let advantage = team.standing - opponent.standing + 20 * lead
  let safeLead = (if contest.clubOf(side).isNational: 7 else: 5) -
    contest.clubOf(side).recentForm div 33
  let least = if lead < safeLead: fullEffort
              elif team.goals > opponent.goals: 60
              else: 75
  max(least, min(fullEffort, 140 - 5 * advantage div 8))

func judgeEfforts*(contest: var Contest) =
  ## Work out how hard both teams try from now on.
  for side in MatchSide: contest.team(side).effort = contest.findEffort(side)

func isAbroad(contest: Contest): bool =
  ## Is one of the teams from another part of the world than the other?
  func region(contest: Contest; side: MatchSide): int =
    contest.game.clubs[contest.clubOf(side).nation.get].region
  not contest.clubOf(homeSide).isNational and
    contest.region(homeSide) != contest.region(awaySide)

func isHostile(contest: Contest): bool =
  ## Is the match at the home side's own ground, or at least in its country?
  let ground = contest.match.venue
  contest.game.isAtHome(contest.team(homeSide).club.get, ground) or
    contest.game.countryOf(ground) == contest.clubOf(homeSide).nation and
    contest.game.countryOf(ground) != contest.clubOf(awaySide).nation

func findNoise(contest: Contest): int =
  ## How much the crowd frightens the away side.
  let fans = contest.team(homeSide).fans
  let part = 100 * fans div contest.match.attendance
  let share = if hushedCrowd in contest.mistakes: wrapByte(part) else: min(part, allFans)
  min(16 * share div 25 - 33, fans div 1000 + 10) + (if contest.isAbroad: 5 else: 0)

func judgeSkills*(contest: var Contest; side: MatchSide) =
  ## Work out what everybody can do who has another place than before.
  let noise = if side == awaySide and contest.isHostile: some(contest.findNoise) else: none(int)
  contest.team(side).zonesWon = default(ZoneCounts)
  contest.team(side).zonesDefended = default(ZoneCounts)
  for shirt in contest.shirtsOnPitch(side):
    let place = contest.clubOf(side).shirts[shirt].place
    if contest.skilledPlaces[side][shirt] == some(place): continue
    template player: untyped = contest.wearerOf(side, shirt)
    let pressure = if noise.isSome: 2 * (noise.get - player.attributes[bigOccasion]) div 3 else: 0
    contest.skills[side][shirt] = player.findTaskSkills(
      place, contest.team(side).appearances[shirt].level, contest.ageOf(player), pressure)
    contest.skilledPlaces[side][shirt] = some(place)
