## Managers of all kinds, and many teams that look for one on the same day.

import std/options
import host/[computer, live_game, manager_careers]
import original_saves/[addresses, original_memory]
import sim/[games, named_values, teams]

const seasonsBegunAt = 0xA44978'u32.listed

type Favorite = enum
  ## Whom many would want at a turn, if nothing spoke against him.
  anybody, whoStillPlays, whoLostHisJob, stranger

func isMeant(favorite: Favorite; manager: Manager; game: Game): bool =
  case favorite
  of anybody: false
  of whoStillPlays: manager.player.isSome
  of whoLostHisJob: manager.club.isNone
  of stranger: not game.isPlayed(manager.nation.get)

func findNeighbor(game: Game; team: ClubId): Option[ClubId] =
  let club = game.clubs[team]
  for id, other in game.clubs:
    if id != team and other.town == club.town and other.nation == club.nation: return some(id)
  none(ClubId)

func listReserves(game: Game; nation: Option[ClubId]): seq[PlayerId] =
  ## Players of a country's clubs who would go for less than others.
  result = @[]
  for id, club in game.clubs:
    if club.nation == nation and not club.isNational and club.squadSize > 16:
      result.add club.squad[16].get

proc mixManagers*(memory: OriginalMemory; turn: int; team: ClubId) =
  ## Give managers all that the board of a team may ask for, so that each reason decides at some
  ## turns.
  let game = memory.readGame
  let neighbor = game.findNeighbor(team)
  let reserves = game.listReserves(game.clubs[team].nation)
  let favorite = low(Favorite).after(turn mod 4)
  for id, manager in game.managers:
    let number = int(id) + turn * 7
    var other = manager
    other.reputation = 40 + number * 37 mod 110
    if number mod 4 == 0: other.favoriteClub = none(ClubId)
    if number mod 9 == 0: other.favoriteClub = other.club
    if number mod 3 == 0 and neighbor.isSome: other.lastClub = neighbor
    if number mod 5 == 0 and manager.human.isNone and manager.player.isNone and reserves.len > 0:
      other.player = some(reserves[number mod reserves.len])
    other.yearsInGame = number mod 6
    if favorite.isMeant(other, game): other.reputation += 50
    memory.writeManager(id, other)

proc varyBoards*(memory: OriginalMemory; seasons: int) =
  ## Let teams be more and less content, since longer and shorter times, some seasons later.
  let game = memory.readGame
  memory.write(seasonsBegunAt, uint8(game.seasonsBegun + seasons))
  for id, club in game.clubs:
    var other = club
    other.monthsInCharge = int(id) mod 40
    other.confidence = int(id) * 53 mod 9000
    memory.writeClub(id, other)

func listTeams*(game: Game; turn: int): seq[ClubId] =
  ## Teams who are to look for a manager at a turn.
  result = @[]
  for id, club in game.clubs:
    if club.manager.isNone or not game.isPlayed(id) or game.isLedByHuman(id) or
        game.managers[club.manager.get].player.isSome: continue
    let every = if club.isNational: 2 elif game.findNeighbor(id).isSome: 4 else: 5
    if int(id) mod every == turn mod every: result.add id

proc dismiss*(computer: Computer; team: ClubId; day: int; isForgotten: bool) =
  ## Let a team without a manager ask for one on a day. The one who had to go knows why. If that is
  ## forgotten, only his notes keep him from the same job.
  computer.noteEnd(team, hasResigned = false)
  let memory = computer.memory
  var club = memory.readClub(team)
  let id = club.manager.get
  var manager = memory.readManager(id)
  manager.lastClub = if isForgotten: none(ClubId) else: some(team)
  if club.isNational: manager.nationalTeam = none(ClubId) else: manager.club = none(ClubId)
  memory.writeManager(id, manager)
  (club.manager, club.daysVacant, club.personality) = (none(ManagerId), 3, day)
  memory.writeClub(team, club)
