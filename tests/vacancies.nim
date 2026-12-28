## Managers whose boards are angry, and jobs that are free.

import std/options
import host/live_game
import original_saves/original_memory
import sim/games except Player
import sim/teams
import walks

type Ties* = tuple[hasClause, isKept, isOver: bool] ## of a player to his club

const
  daysOfGame* = 100 ## so many have gone by when the boards decide
  allTies*: array[4, Ties] = [(false, false, false), (true, false, false), (true, true, false),
                              (false, false, true)]
  tempted* = 16 ## the place of a player in the squad

proc displease*(memory: OriginalMemory; every: int) =
  ## Let the boards of some teams be angry with a manager who has had enough time.
  for id, club in memory.readGame.clubs:
    if club.manager.isNone or int(id) mod every != 0: continue
    var other = club
    (other.confidence, other.pastConfidence, other.trust, other.monthsInCharge) = (1, 1, 1, 12)
    var manager = memory.readManager(club.manager.get)
    manager.reputation = min(manager.reputation, 90)
    memory.writeManager(club.manager.get, manager)
    memory.writeClub(id, other)

proc empty*(memory: OriginalMemory; every: int) =
  ## Let some teams that are played have looked for a manager for a while. Reserves have none.
  let game = memory.readGame
  for id, club in game.clubs:
    if club.manager.isNone or not game.isPlayed(id): continue
    if int(id) mod every != 0 and not club.isReserveTeam: continue
    var (other, manager) = (club, game.managers[club.manager.get])
    if manager.human.isSome or manager.player.isSome: continue
    other.manager = none(ManagerId)
    other.daysVacant = if club.isReserveTeam: 0 else: 3
    if club.isNational: manager.nationalTeam = none(ClubId) else: manager.club = none(ClubId)
    memory.writeClub(id, other)
    memory.writeManager(club.manager.get, manager)

func findTeam*(game: Game; name: string): ClubId =
  for id, club in game.clubs:
    if club.englishLongName == name: return id
  raise newException(KeyError, name)

proc leaveVacant*(memory: OriginalMemory; name: string) =
  ## Let a team look for a manager on the first day, when the people who play are the best and the
  ## others not good.
  let game = memory.readGame
  let team = game.findTeam(name)
  var club = game.clubs[team]
  for id, manager in game.managers:
    var other = manager
    other.reputation = if manager.human.isSome: 200 else: manager.reputation div 2
    if manager.human.isSome: other.yearsInGame = 5
    if other.club == some(team): other.club = none(ClubId)
    if other.nationalTeam == some(team): other.nationalTeam = none(ClubId)
    memory.writeManager(id, other)
  (club.manager, club.daysVacant, club.personality) = (none(ManagerId), 3, daysOfGame)
  memory.writeClub(team, club)
  var own = memory.readClub(arsenal)
  own.monthsInCharge = 12
  memory.writeClub(arsenal, own)

proc tempt*(memory: OriginalMemory; ties: Ties) =
  ## Let one of the person's players be the best for the free job at Liverpool.
  memory.leaveVacant("Liverpool")
  let team = memory.readGame.findTeam("Liverpool")
  memory.shrink(team, 25) # so that there is room for him
  let id = memory.readClub(arsenal).squad[tempted].get
  var player = memory.readPlayer(id)
  var isFound = false
  for number, manager in memory.readGame.managers:
    var other = manager
    other.reputation = manager.reputation div 4
    if not isFound and manager.club.isNone and manager.nationalTeam.isNone:
      isFound = true
      (other.reputation, other.player, other.nation) = (110, some(id), player.nation)
      other.favoriteClub = some(team)
      player.manager = some(number)
    memory.writeManager(number, other)
  if ties.hasClause: player.clauses.incl managementRelease
  if ties.isKept: player.transferStatus = keptByClub
  player.isContractOver = ties.isOver
  memory.writePlayer(id, player)
