## What the days do to the players, by the port's rules in the middle of the original's routine. The
## original still tells about it, and goes on with contracts and transfers.

import std/[options, sets, tables]
import ../sim/[development, games, health, random, squads, teams]
import computer, completion_bridge, fixture_list, guest_memory, injuries_bridge, layout, live_game,
    live_random, partial_game, player_questions, processor

const
  nextPlayerAt = 0x62A01'u32 ## in a loop over all players, after what happens once a year
  tellAboutInjuryAt = 0x62A6E'u32
  tellAboutReturnAt = 0x63075'u32
  recoveredAt = 0x6345A'u32 ## where it goes on with bans, with 0 in `edx`
  playerAt = 0x3E'u32 ## from `ebp`
  playersDoneAt = 0x652E1'u32
  leaveAt = 0x65412'u32
  preseasonStart = (month: 7, day: 16)
  chance = -1

type Day = ref object
  ## What stays the same for all players.
  partial: PartialGame
  teams: HashSet[ClubId] ## that were read today
  matches: Table[ClubId, Option[int]] ## the days until the next match of each team seen so far

template game(day: Day): untyped = day.partial.game

proc begin(day: Day) =
  day.partial.refreshFacts
  day.teams.clear
  day.matches.clear

proc readTeam(day: Day; team: ClubId) =
  ## Read a team, once a day.
  if not day.teams.containsOrIncl(team): day.partial.refresh(team)

proc daysToMatch(day: Day; computer: Computer; team: ClubId): Option[int] =
  day.matches.withValue(team, days): return days[]
  result = computer.countDaysToMatch(team, day.game.today.get)
  day.matches[team] = result

proc readPlans(day: Day; computer: Computer; id: PlayerId; player: Player): Plans =
  ## The search for a match takes long, so it is only for the teams that matter.
  let (team, nation) = (player.playsFor, player.nation.get)
  day.readTeam(team)
  day.readTeam(nation)
  if day.game.isPlayed(team): result.clubMatch = day.daysToMatch(computer, team)
  if player.isWithCountry(day.game.clubs[nation], id):
    result.countryMatch = day.daysToMatch(computer, nation)

proc injure(computer: Computer; id: PlayerId; injury: int) =
  ## Let something happen to a player outside of a match.
  let memory = computer.memory
  var random = memory.readRandom
  let area = random.below(2)
  memory.writeRandom(random)
  computer.call(injureAt, {eax: int(id), edx: area, ebx: injury, ecx: 0})

proc spreadIllness(computer: Computer; day: Day; id: PlayerId; sick: Player) =
  ## Let those catch it who are with him now.
  let memory = computer.memory
  let team = if computer.isAwayWithCountry(id): sick.nation.get else: sick.playsFor
  day.partial.refresh(team)
  for other in day.game.clubs[team].squadPlayers:
    day.partial.refresh(other)
    var random = memory.readRandom
    let isCaught = day.game.players[other].catches(sick, random)
    memory.writeRandom(random)
    if isCaught: computer.injure(other, ord(sick.injury))

proc passDay(computer: Computer; day: Day; id: PlayerId): Address =
  ## Do all that happens to the health of a player. Returns where the original goes on.
  let memory = computer.memory
  var player: Player
  memory.refresh(id, player)
  let plans = day.readPlans(computer, id, player)
  let isTraining = day.game.isTraining(player, plans)
  var random = memory.readRandom
  if isTraining and player.daysInjured == 0 and player.hurtsHimself(random):
    memory.writeRandom(random)
    computer.injure(id, chance)
    return tellAboutInjuryAt
  if player.daysInjured != 0 and not player.isInjuryKnown: return tellAboutInjuryAt
  let isHealing = player.isHealing(random)
  let today = day.game.today.get
  if isHealing: player.heal(random)
  elif (today.month, today.day) == preseasonStart:
    player.startPreseason(computer.countDaysToSeason(player.club.get, today))
  elif isTraining: player.train(random)
  else: player.rest(random)
  if isHealing and (player.daysInjured == 0 or player.isInfectious and isTraining):
    memory.writePlayer(id, player)
    memory.writeRandom(random)
    if player.daysInjured == 0: return tellAboutReturnAt
    computer.spreadIllness(day, id, player)
    random = memory.readRandom
  player.recover(random)
  memory.writePlayer(id, player)
  memory.writeRandom(random)
  recoveredAt

proc swapAbilities(computer: Computer; day: Day) =
  ## At the end of the day.
  let memory = computer.memory
  var random = memory.readRandom
  day.partial.refreshFacts
  let pair = day.game.drawSwap(memory.readOthers, random)
  memory.writeRandom(random)
  if pair.isSome:
    var players: array[2, Player]
    for i, id in pair.get: memory.refresh(id, players[i])
    swap(players[0].ability, players[1].ability)
    for i, id in pair.get: memory.writePlayer(id, players[i])
  computer.processor[eip] = leaveAt.listed

proc passDays*(computer: Computer) =
  ## Take over from now on.
  let day = Day(partial: computer.memory.newPartialGame)
  computer.onReaching(nextPlayerAt, proc (computer: Computer) =
    let id = PlayerId(computer.memory.read(computer.processor[ebp] + playerAt, int16))
    # A game that goes on from a snapshot may be in the middle of the players.
    if int(id) == 0 or day.game.today.isNone: day.begin
    let next = computer.passDay(day, id)
    if next == recoveredAt: computer.processor[edx] = 0
    computer.processor[eip] = next.listed)
  computer.onReaching(playersDoneAt, proc (computer: Computer) = computer.swapAbilities(day))
