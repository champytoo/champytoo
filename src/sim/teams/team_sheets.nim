## The teams of a match before it begins: who can play today, whom a computer manager names, how
## well everybody will play, and what they wear.

import std/[math, options]
import ../[lists, teams]
import ../matches/[contests, permits, team_spirit]
import ../players/[bans, morale, skills]
import availability, selection, squads

# --- Obstacles ---
# What keeps a player of a team from today's match.

type Obstacle* = enum
  isLentOut, isInjured, lacksPermit
  servesCountry ## he is with his national team
  staysWithClub ## his national team plays today without him
  isCupTied
  movedTooLate ## to play in this competition
  isSuspended
  isRefused ## by the club that he is borrowed from, as it is the opponent

proc findObstacleHere(contest: Contest; side: MatchSide; id: PlayerId): Option[Obstacle] =
  ## The first thing that keeps a player from the match, if he is with the team at all.
  template player: untyped = contest.game.players[id]
  let team = contest.team(side).club.get
  if player.daysInjured != 0: return some(isInjured)
  if not player.hasWorkPermit: return some(lacksPermit)
  let isAway = contest.stage.isWithCountry(contest, id)
  if isAway and some(team) != player.nation and not contest.clubOf(side).isUnder21:
    return some(servesCountry)
  if contest.game.isNational(team) and not isAway and not player.isMadeUp:
    return some(staysWithClub)
  let bar = contest.stage.findCupBar(contest, side, id)
  if bar.isSome: some(if bar.get == justMoved: movedTooLate else: isCupTied)
  elif contest.game.banIn(id, contest.match.competition) == bannedNow: some(isSuspended)
  elif contest.game.isBorrowed(team, player) and player.club == contest.team(side.other).club:
    some(isRefused)
  else: none(Obstacle)

proc findObstacle*(contest: Contest; side: MatchSide; id: PlayerId): Option[Obstacle] =
  ## The first thing that keeps a player of the squad from the match.
  let team = contest.team(side).club.get
  if contest.game.isLentOut(team, contest.game.players[id]): some(isLentOut)
  else: contest.findObstacleHere(side, id)

# --- Naming ---
# Whom a computer manager names, and who else has to hear of it.

type
  Naming* = enum
    ## What somebody is named as.
    asCaptain, inTeam, asSubstitute
  Guests* = array[Naming, seq[PlayerId]]

const fewestPlayers* = 8 ## a team with less cannot play

proc findAvailable(contest: var Contest; side: MatchSide): int =
  ## Note who can play today, and count them. Those who are lent out seem to be there at first.
  result = 0
  for member in contest.clubOf(side).squadPlayers:
    let obstacle = contest.findObstacleHere(side, member)
    contest.game.players[member].isUnavailable = obstacle.isSome
    if obstacle.isNone: inc result

proc countAvailable*(contest: Contest; side: MatchSide): int =
  ## How many of a team can play today, without those who are lent out.
  result = 0
  for member in contest.clubOf(side).squadPlayers:
    if contest.findObstacle(side, member).isNone: inc result

func missLentOut(contest: var Contest; side: MatchSide): bool =
  ## Leave out those of the named who are lent out, and note how much the club misses them. Were
  ## there any?
  result = false
  for shirt in 1 .. contest.lastShirt:
    let wearer = contest.clubOf(side).shirts[shirt].wearer
    if wearer.isNone: continue
    template player: untyped = contest.game.players[wearer.get]
    if contest.game.isLentOut(contest.team(side).club.get, player):
      let isMissed = shirt <= lineupSize or player.loanUse != unused # even twice on the bench
      player.loanUse = if isMissed: LoanUse.playing else: LoanUse.onBench
      player.isUnavailable = true
      result = true

proc nameTeam*(contest: var Contest; side: MatchSide; wish: Wish): bool =
  ## Let a computer manager name his team. Returns false if there are too few players.
  if contest.findAvailable(side) < fewestPlayers: return false
  let order = Order(club: contest.team(side).club.get, side: side, wish: wish)
  while true:
    contest.clubOf(side) = contest.game.chooseTeam(contest.match, order, contest.random,
                                                    strangersAtHome in contest.mistakes)
    if not contest.missLentOut(side): break
  contest.clubOf(side).lastWish = ord(wish)
  true

func findGuests*(contest: Contest; side: MatchSide): Guests =
  ## Those of the named whose own club is led by a person, as when a country calls them up. Who is
  ## lent out plays for another club anyway.
  result = default(Guests)
  for shirt in 1 .. contest.lastShirt:
    let wearer = contest.clubOf(side).shirts[shirt].wearer
    if wearer.isNone: continue
    template player: untyped = contest.game.players[wearer.get]
    let club = player.club
    if club.isNone or not contest.game.isLedByHuman(club.get): continue
    if contest.game.isLentOut(club.get, player): continue
    let role = if shirt == contest.clubOf(side).captain: asCaptain
               elif shirt <= lineupSize: inTeam
               else: asSubstitute
    result[role].add wearer.get

func hasAny*(guests: Guests): bool =
  for named in guests:
    if named.len > 0: return true
  false

func countNamed*(contest: Contest; side: MatchSide): int =
  ## How many shirts of a team have a wearer.
  result = 0
  for shirt in 1 .. contest.lastShirt:
    if contest.clubOf(side).shirts[shirt].wearer.isSome: inc result

# --- Day levels ---
# What it means for everybody to be named or not, and how well those who are can play today. That is
# mostly luck, but the steady, the happy and those who feel at home have more of it.

const
  mostHappiness = 10 ## for who plays for his country
  mostStress = 20
  tense = 15 ## from here on nerves count besides the morale
  bestLuck = (club: 20, country: 30)
  luckyHere = (club: 10, country: 12) ## how much less luck it takes where no league is played
  leadingInfluence = 10 ## what a player has to have more than to steady the others

proc tellIfNamed(contest: var Contest; side: MatchSide; id: PlayerId) =
  ## Let a player of the squad know whether he was named. Who plays gets used to his place, and is
  ## happy to play for his country.
  template player: untyped = contest.game.players[id]
  let team = contest.team(side).club.get
  let shirt = contest.clubOf(side).findShirt(id)
  player.matchShirt = shirt.get(0)
  if shirt.isNone: return
  let isPlaying = shirt.get <= lineupSize
  contest.team(side).appearances[shirt.get].status =
    if isPlaying: AppearanceStatus.playing else: AppearanceStatus.onBench
  if not isPlaying: return
  if not contest.game.isBorrowed(team, player):
    contest.stage.notePlace(contest, id, contest.clubOf(side).shirts[shirt.get].place)
  if contest.game.isNational(team):
    let happiness = contest.random.below(mostHappiness)
    player.changeMorale(happiness, contest.ageOf(player),
                        contest.game.motivationFor(player.club.get), contest.random)

func findNerve(contest: Contest; side: MatchSide; player: Player): int =
  ## How ready a player is, from 1 to 20: his morale, and in great matches how he bears them. They
  ## are harder for those who are new in the team.
  let stress = min((100 - player.settled) div 10 + contest.team(side).importance, mostStress)
  if stress < tense: player.morale else: player.nerve(stress)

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
  let steadiness = (nerve - usualMorale) div 3 + player.attributes[consistency] +
                   contest.random.upTo(leader)
  result = player.ability
  if clamp(steadiness, 1, mostSkill) < trouble:
    result -= contest.random.upTo(100 - (if isPlayed: 1 else: 4) * nerve)
  else:
    let share = contest.random.below(5) + 1
    result += contest.random.upTo(share * (nerve - usualMorale))
  result -= (if player.isMadeUp: contest.random.below(50) else: player.findStrangeness(club))
  result = min(result, player.potential)

func findLeader(contest: Contest; side: MatchSide): int =
  ## How much the most influential of those who begin the match steadies the others.
  result = 0
  for shirt in 1 .. lineupSize:
    if contest.clubOf(side).shirts[shirt].wearer.isNone: continue
    result = max(result, contest.wearerOf(side, shirt).attributes[influence] - leadingInfluence)

func findDayLevels(contest: var Contest; side: MatchSide) =
  ## Work it out for everybody in the team, and see whether somebody is in goal. A leader among
  ## those who begin steadies everybody, and one among the substitutes himself.
  let isByNumber = leaderByNumber in contest.mistakes
  contest.team(side).hasGoalkeeper = false
  var leader = if isByNumber: 0 else: contest.findLeader(side)
  for shirt in 1 .. contest.lastShirt:
    if contest.isInGoal(side, shirt): contest.team(side).hasGoalkeeper = true
    if contest.clubOf(side).shirts[shirt].wearer.isNone: continue
    template player: untyped = contest.wearerOf(side, shirt)
    let steadier = max(leader, player.attributes[influence] - leadingInfluence)
    if isByNumber: leader = steadier
    contest.team(side).appearances[shirt].ownLevel = contest.drawLevel(side, player, steadier)

proc prepare*(contest: var Contest; side: MatchSide) =
  ## Hand out the shirts, and work out how good the team is today with those who were named.
  let squad = contest.clubOf(side) # a copy: the players change meanwhile
  for member in squad.squadPlayers: contest.tellIfNamed(side, member)
  contest.findDayLevels(side)
  contest.judgeTeam(side)
  contest.judgeSkills(side)

func makeUpResult*(contest: var Contest) =
  ## Think of some goals for a match that cannot be played, more for the better team.
  const
    chances: array[MatchSide, int] = [3, 2]
    mostLuck = 4
    needsWinner = {penaltyShootout, extraTimeAndPenalties .. suddenDeath}
  template level(side: MatchSide): int = contest.clubOf(side).standing div 10
  while true:
    for side in MatchSide:
      let advantage = clamp(level(side) - level(side.other), 0, mostLuck)
      contest.team(side).goals = contest.random.below(advantage + chances[side])
    if not contest.match.isLevel or contest.match.rules.afterDraw notin needsWinner: return

# --- Shirt colors ---
# The colors that the teams of a match wear. If the shirts are too much alike one of them changes.

type Hue = enum
  ## The colors that shirts can have, each in five shades but for the first two.
  black, white, red, orange, yellow, green, blue, purple, gray, cyan, teal, maroon

const
  # Places in the palette.
  blackShade = 128
  whiteShades = [129, 130]
  firstShade = 133 ## of red, before those of all others
  shadesPerHue = 5
  darkestBlue = 157

  lookAlikes: array[Hue, set[Hue]] = [
    {black, purple, maroon}, {white, cyan}, {red, orange, purple, maroon}, {red, orange, yellow},
    {orange, yellow}, {green, teal}, {blue, purple, teal, maroon},
    {black, red, blue, purple, maroon}, {gray, cyan, teal}, {white, gray, cyan, teal},
    {green, blue, gray, cyan, teal}, {black, red, blue, purple, maroon}]

func hueOf(shade: int): Option[Hue] =
  if shade == blackShade: some(black)
  elif shade in whiteShades: some(white)
  elif shade >= firstShade: Hue.numbered(ord(red) + (shade - firstShade) div shadesPerHue)
  else: none(Hue)

func areAlike(one, other: Colors): bool =
  ## Would the shirts of two teams be mistaken for each other? The darkest blue looks black.
  let hues = [one.background.hueOf, other.background.hueOf]
  if hues[0].isNone or hues[1].isNone: return false
  hues[1].get in lookAlikes[hues[0].get] or
    hues[0].get == black and other.background == darkestBlue or
    hues[1].get == black and one.background == darkestBlue

func swapped(colors: Colors): Colors = Colors(text: colors.background, background: colors.text)

func chooseColors*(contest: var Contest) =
  ## Dress both teams. In the Champions League it is the home side that changes, elsewhere the away
  ## side; if its other colors are no better it wears its colors the other way round.
  for side in MatchSide: contest.team(side).colors = contest.clubOf(side).homeColors
  let isHomeChanging =
    contest.match.competition.get == contest.game.famous[championsLeague]
  let changing = if isHomeChanging: homeSide else: awaySide
  let (usual, second) = (contest.clubOf(changing).homeColors, contest.clubOf(changing).awayColors)
  for colors in [second, usual.swapped, second.swapped]:
    if not areAlike(contest.team(homeSide).colors, contest.team(awaySide).colors): return
    contest.team(changing).colors = colors
