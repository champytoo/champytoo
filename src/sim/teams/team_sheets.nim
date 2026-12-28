## The teams of a match before it begins: whom a computer manager names, and what it means for
## everybody to be named or not.

import std/options
import ../[lists, teams]
import ../matches/[contests, day_levels, obstacles, team_spirit]
import ../players/morale
import selection, squads

type
  Naming* = enum
    ## What somebody is named as.
    asCaptain, inTeam, asSubstitute
  Guests* = array[Naming, seq[PlayerId]]

const
  fewestPlayers* = 8 ## a team with less cannot play
  mostHappiness = 10 ## for who plays for his country

proc findAvailable(contest: var Contest; side: MatchSide): int =
  ## Note who can play today, and count them. Those who are lent out seem to be there at first.
  result = 0
  for member in contest.clubOf(side).squadPlayers:
    let obstacle = contest.findObstacleHere(side, member)
    contest.game.players[member].isUnavailable = obstacle.isSome
    if obstacle.isNone: inc result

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

proc giveShirt(contest: var Contest; side: MatchSide; id: PlayerId) =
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

proc prepare*(contest: var Contest; side: MatchSide) =
  ## Hand out the shirts, and work out how good the team is today with those who were named.
  let squad = contest.clubOf(side) # a copy: the players change meanwhile
  for member in squad.squadPlayers: contest.giveShirt(side, member)
  contest.findDayLevels(side)
  contest.judgeTeam(side)
  contest.judgeSkills(side)

func countNamed*(contest: Contest; side: MatchSide): int =
  ## How many shirts of a team have a wearer.
  result = 0
  for shirt in 1 .. contest.lastShirt:
    if contest.clubOf(side).shirts[shirt].wearer.isSome: inc result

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
