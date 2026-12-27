## Teams with too few players, filled up in the place of the original's routine.

import std/options
import ../sim/[foreigners, games, matches, new_names, new_players, squad_filling, squads, teams]
import computer, guest_memory, layout, live_game, live_match, live_names, new_names_bridge
import partial_game, processor, stand_ins

const
  fillUpAt* = 0x65DB0'u32
  sendAwayAt* = 0x669CC'u32
  isBannedAt = 0x67B28'u32
  isSuspendedAt = 0x67A68'u32
  suspended = 2 ## its answer, if he is
  isFilledAt = 0xA0572C'u32.listed ## a byte for each team
  playersAt = 0x1F3DE0'u32.listed
  playerSize = 0x168
  markAt = 0x28'u32
  isUsedAt = 0x1EA0B8'u32.listed ## a byte for each player, also of those who are made up
  mostPlayers = 10000
  mostNew = 40 ## for one team
  anyForeigners = 16
  freshParts = [(0x0D, 1), (0x8D, 50), (0xC9, 1), (0x102, 0x60)] ## where a new player has zeros
  levelNowAt = 0x22'u32
  (askingPriceAt, unknownC4At) = (0x7A'u32, 0xC4'u32)

func recordOf(id: PlayerId): Address = playersAt + Address(int(id) * playerSize)

func findSpareIds(memory: GuestMemory; playerCount: int): seq[PlayerId] =
  for number in playerCount ..< mostPlayers:
    if result.len == mostNew: return
    if memory.read(isUsedAt + Address(number), uint8) == 0: result.add PlayerId(number)

func chooseNames(game: Game; world: World; id: ClubId): NameChoice =
  ## What new players of a team can be called.
  let team = game.clubs[id]
  let home = if team.isUnder21 or not team.isNational: team.nation.get else: id
  func list(kind: NameKind): seq[int] =
    var random = beginNames(int(id), kind, game.clubs[home].whim)
    listNames(world.names, world.homes, home, kind, random)
  NameChoice(first: list(firstName), family: list(familyName))

proc writeNewPlayer(memory: GuestMemory; newPlayer: NewPlayer) =
  ## Copy the model, and change what is different.
  let start = newPlayer.id.recordOf
  copyMem(memory.place(start, playerSize), memory.place(newPlayer.model.recordOf, playerSize),
          playerSize)
  for (offset, size) in freshParts: zeroMem(memory.place(start + Address(offset), size), size)
  var player: Player
  memory.refresh(newPlayer.id, player)
  newPlayer.change(player)
  memory.writePlayer(newPlayer.id, player)
  memory.write(start + levelNowAt, int16(newPlayer.ability))
  for i, name in [newPlayer.firstName, newPlayer.familyName]:
    memory.write(start + Address(4 * i), memory.readNameText(name))
  memory.write(isUsedAt + Address(int(newPlayer.id)), 1'u8)
  # The original wants to change this in the new player, but always does so in the first one after
  # the list of real players.
  let spare = PlayerId(memory.countPlayers).recordOf
  memory.write(spare + askingPriceAt, 1.0)
  memory.write(spare + unknownC4At, 1'u8)

proc canPlayToday(computer: Computer; partial: PartialGame; match: Match; club: ClubId;
                  id: PlayerId): bool =
  ## Can a player of the team play in today's match, for all that is known before it?
  template game: untyped = partial.game
  let player = game.players[id]
  partial.refresh(player.nation.get)
  let competition = match.competition.get
  template answer(listing: Address; registers: openArray[(Register, int)]): int32 =
    computer.call(listing, registers) and 0xFF
  let isGuest = player.isOnLoan and player.loanClub == some(club) and not game.isNational(club)
  let owners = if match.teams[homeSide].club == some(club): awaySide else: homeSide
  player.daysInjured == 0 and
    (game.competitions[competition].foreigners >= anyForeigners or
     not game.isForeigner(player, club)) and
    answer(isBannedAt, {eax: int(id), edx: int(club), ebx: int(competition)}) == 0 and
    answer(isSuspendedAt, {eax: int(id), edx: int(competition)}) != suspended and
    not (isGuest and match.teams[owners].club == player.club)

proc refreshFor(partial: PartialGame; memory: GuestMemory; id: ClubId; spareIds: seq[PlayerId]) =
  ## All that has to be known to fill up a team.
  partial.refreshFacts
  for number in 0 ..< memory.countPlayers: partial.refreshBasics(PlayerId(number))
  for spare in spareIds: partial.refreshBasics(spare)
  partial.refreshTeam(id)

proc writeFilling(memory: GuestMemory; game: Game; filling: Filling; playerCount: int) =
  ## Store who is new, and who belongs to the team.
  for number in 0 ..< playerCount:
    memory.write(PlayerId(number).recordOf + markAt, uint8(game.players[PlayerId(number)].isMarked))
  for newPlayer in filling.newPlayers: memory.writeNewPlayer(newPlayer)
  memory.writeClub(filling.club, game.clubs[filling.club])

proc fillUp(computer: Computer; partial: PartialGame; id: ClubId; isForMatch: bool) =
  ## Do all that the original's routine does for a team.
  let memory = computer.memory
  let world = World(names: memory.readNames, homes: memory.readHomes,
                    playerCount: memory.countPlayers,
                    spell: proc (place: int): string = memory.readText(memory.readNameText(place)))
  var filling = Filling(club: id, spareIds: memory.findSpareIds(world.playerCount))
  partial.refreshFor(memory, id, filling.spareIds)
  filling.choice = partial.game.chooseNames(world, id)
  partial.game.fillSquad(filling, world)
  memory.writeFilling(partial.game, filling, world.playerCount)
  let match = memory.readMatch
  if isForMatch: partial.refresh(match.competition.get)
  proc canPlay(player: PlayerId): bool =
    if isForMatch: computer.canPlayToday(partial, match, id, player)
    else: partial.game.players[player].daysInjured == 0
  partial.game.fillTeam(filling, canPlay, world)
  memory.writeFilling(partial.game, filling, world.playerCount)
  for i in 1 .. filling.attempts + ord(high(NameKind)): computer.restartRandom

proc sendAway(computer: Computer; partial: PartialGame; id: ClubId) =
  ## Let a team go on with nobody but its own players.
  let memory = computer.memory
  partial.refreshTeam(id)
  for player in partial.game.sendGuestsAway(id, memory.countPlayers):
    memory.write(isUsedAt + Address(int(player)), 0'u8)
  memory.writeClub(id, partial.game.clubs[id])

proc fillUpTeam*(computer: Computer; id: ClubId; isForMatch: bool) =
  ## Make up players for a team that has too few, for today's match or for a look at it.
  let isFilled = isFilledAt + Address(int(id))
  if computer.memory.read(isFilled, uint8) == 1: return
  computer.fillUp(computer.memory.newPartialGame, id, isForMatch)
  computer.memory.write(isFilled, 1'u8)

proc sendGuestsAway*(computer: Computer; id: ClubId) =
  ## Take them away again.
  let isFilled = isFilledAt + Address(int(id))
  if computer.memory.read(isFilled, uint8) == 0: return
  computer.sendAway(computer.memory.newPartialGame, id)
  computer.memory.write(isFilled, 0'u8)

proc fillUpTeams*(computer: Computer) =
  ## Take over from now on. `eax` is the team; `edx` says if today's match is what it is for.
  computer.standInFor(fillUpAt, proc (computer: Computer; registers: Registers): int32 =
    computer.fillUpTeam(ClubId(registers.readShort(eax)),
                        isForMatch = (registers[edx] and 0xFF) != 0))
  computer.standInFor(sendAwayAt, proc (computer: Computer; registers: Registers): int32 =
    computer.sendGuestsAway(ClubId(registers.readShort(eax))))
