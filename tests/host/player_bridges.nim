## Rules for players in the place of the original's: new ones, injuries, and who may play.

import std/options
import addresses, computer, live_game, live_market, partial_game, processor
import io/records
import original_saves/[competition_reader, fixture_reader, game_reader, history_reader,
                       original_memory]
import sim/[bugs, games, random]
import sim/competitions/fixtures
import sim/matches/[matches, permits]
import sim/players/[bans, health, injuries, new_players]
import sim/start/[beginnings, missing_facts, profiles]
import sim/teams/[availability, squad_filling, squads]

# --- Completion bridge ---
# What the database does not know of the players, made up in the place of the original's routine.

proc readOthers*(memory: OriginalMemory): Others =
  ## All players, each read when he is looked at.
  Others(count: memory.countPlayers,
         look: proc (id: PlayerId): Profile = memory.readProfile(id))

proc complete*(memory: OriginalMemory; partial: PartialGame; id: PlayerId) =
  ## Make up what is not known of a player. What has to be known for it gets into the partial game.
  partial.refreshFacts
  partial.refresh(id)
  partial.refresh(partial.game.players[id].nation.get)
  partial.refresh(partial.game.players[id].club.get)
  var random = memory.readRandom
  memory.writePlayer(id, partial.game.complete(id, memory.readOthers, pageBugs, random))
  memory.writeRandom(random)

proc completePlayers*(computer: Computer) =
  ## Take over from now on. `eax` is the player.
  let partial = computer.memory.newPartialGame
  computer.standInFor(completeAt, proc (computer: Computer; registers: Registers) =
    computer.memory.complete(partial, PlayerId(registers.readShort(eax))))

# --- Injuries bridge ---
# Injuries, in the place of the original's routine.

const
  chance = -1 ## instead of the number of an injury

proc write*(memory: OriginalMemory; exchange: Exchange) =
  ## Let somebody become as good as an injured player was.
  var player: Player
  memory.refresh(exchange.player, player)
  player.ability = exchange.ability
  memory.writePlayer(exchange.player, player)

func readAccident(registers: Registers): Accident =
  ## `edx` is the area, or from 2 on the least number of days, `ebx` the injury, and `ecx` says if
  ## it was in a match, or how many more days it can last.
  let number = int(cast[int8](registers[ebx] and 0xFF))
  let area = int(registers[edx] and 0xFF)
  let more = int(registers[ecx] and 0xFF)
  let isPlanned = area > ord(high(Area))
  if number != chance: result.injury = some(number.meaning(Injury))
  if isPlanned: result.days = some((area, more)) else: result.isInMatch = more != 0
  result.area = if area == 0: lowerHalf else: upperHalf

proc injure*(memory: OriginalMemory; partial: PartialGame; id: PlayerId;
             accident: Accident): Option[Exchange] =
  ## Let a player have an accident. What has to be known for it gets into the partial game.
  partial.refreshFacts
  partial.refresh(id)
  var player = partial.game.players[id]
  partial.refresh(player.club.get)
  partial.refreshLeader(player.club.get)
  var random = memory.readRandom
  result = partial.game.injure(id, player, accident, memory.readOthers, random)
  memory.writePlayer(id, player)
  if result.isSome: memory.write(result.get)
  memory.writeRandom(random)

proc injurePlayers*(computer: Computer) =
  ## Take over from now on. `eax` is the player.
  let partial = computer.memory.newPartialGame
  computer.standInFor(injureAt, proc (computer: Computer; registers: Registers) =
    let player = PlayerId(registers.readShort(eax))
    discard computer.memory.injure(partial, player, registers.readAccident))

# --- Beginnings bridge ---
# What a player is like when he comes into the game, in the place of the original's routine.

proc refreshFor(partial: PartialGame; memory: OriginalMemory; id: PlayerId): Player =
  ## All that has to be known about a player who comes, with his names.
  partial.refreshFacts
  result = memory.readPlayer(id)
  let club = result.club.get
  partial.refresh(club)
  partial.refreshLeader(club)
  for nation in [result.nation, partial.game.clubs[club].nation]:
    if nation.isSome: partial.refresh(nation.get)

proc begin*(memory: OriginalMemory; game: Game; id: PlayerId; somebody: Player; others: Others;
            isNewcomer: bool; misjudged: set[Misjudgement]; random: var Random): Beginning =
  ## Store what a player is like. What is `misjudged` stays wrong.
  var player = somebody
  result = game.begin(id, player, others, isNewcomer, misjudged, random)
  if result.exchange.isSome: memory.write(result.exchange.get)
  memory.writePlayer(id, player)
  memory.writeHabits(id, result.habits)

proc beginPlayer*(live: LiveMarket; partial: PartialGame; id: PlayerId;
                  isNewcomer: bool; misjudged: set[Misjudgement]) =
  ## Decide what a player is like now. A newcomer comes for somebody who retired.
  let memory = live.computer.memory
  let player = partial.refreshFor(memory, id)
  var random = memory.readRandom
  let beginning = memory.begin(partial.game, id, player, memory.readOthers, isNewcomer,
                               misjudged, random)
  memory.writeRandom(random)
  if beginning.wayOut.isSome: live.release(id, beginning.wayOut.get)

proc beginPlayers*(live: LiveMarket; misjudged: set[Misjudgement]) =
  ## Take over from now on. `eax` is the player; `edx` says if he comes for somebody who retired.
  let partial = live.computer.memory.newPartialGame
  live.computer.standInFor(beginAt, proc (computer: Computer; registers: Registers) =
    live.beginPlayer(partial, PlayerId(registers.readShort(eax)),
                     isNewcomer = (registers[edx] and 0xFF) != 0, misjudged))

# --- New names bridge ---
# The list of names for a new player, in the place of the original's.

const
  personalityAt = 0x585819'u32.listed

proc restartRandom*(computer: Computer) =
  ## Let everything random after this depend on the time of day, as the original does.
  computer.call(restartRandomAt, {eax: int(computer.call(readClockAt, noRegisters))})

func readPersonality(memory: OriginalMemory; club: int): int =
  int(memory.read(personalityAt + uint32(club * clubSize), uint8))

proc listNewNames*(computer: Computer) =
  ## Take over the list from now on. The original wants the names from country `edx`, of the kind
  ## `ebx`, at the address `ecx`, and how many there are at the address on the stack. What `eax`,
  ## the kind and the country are decides where the list begins, so it is the same each time.
  computer.standInFor(listNamesAt, stackArguments = 1,
                      standIn = proc (computer: Computer; registers: Registers) =
    let memory = computer.memory
    let nation = registers.readShort(edx)
    let kind = registers.readByte(ebx).meaning(NameKind)
    var random = beginNames(registers.readShort(eax), kind, memory.readPersonality(nation))
    let list = listNames(memory.readNames, memory.readHomes, ClubId(nation), kind, random)
    for i, number in list: memory.write(registers[ecx] + uint32(4 * i), uint32(number))
    memory.write(memory.read(registers[esp] + 4, Address), uint32(list.len))
    computer.restartRandom)

# --- Live permits ---
# Whether players are there for a match, by the port's rules and the memory of the original.

type Permits* = ref object
  memory: OriginalMemory
  partial: PartialGame

proc newPermits*(memory: OriginalMemory): Permits =
  Permits(memory: memory, partial: newPartialGame(memory))

template game(permits: Permits): Game = permits.partial.game

proc refresh(permits: Permits; player: PlayerId; competition: Option[CompetitionId]) =
  permits.partial.refreshFacts
  permits.partial.refresh(player)
  if competition.isSome: permits.partial.refresh(competition.get)

proc findBan*(permits: Permits; player: PlayerId; competition: Option[CompetitionId]): BanState =
  ## Is he banned from a competition, or at home if none is given?
  permits.refresh(player, competition)
  permits.game.banIn(player, competition)

proc findCupBar*(permits: Permits; player: PlayerId; team: ClubId;
                 competition: CompetitionId): Option[Notice] =
  ## Why a player of a team is not allowed in a competition.
  permits.refresh(player, some(competition))
  permits.partial.refresh(team)
  let club = permits.game.players[player].club
  permits.game.findCupBar(
    player, team, competition, permits.memory.readEligibility(player, competition),
    isOwnClubEntered = club.isSome and club.get in permits.memory.readEntrants(competition))

proc findUnder21(permits: Permits; country: ClubId): Option[ClubId] =
  ## A country's team of players under 21. Only such teams are asked for their names.
  let name = permits.memory.readClub(country).longName & " U21"
  for number in 0 ..< permits.memory.count(clubTable):
    var club: Club
    permits.memory.refresh(ClubId(number), club)
    if club.isUnder21 and permits.memory.readClub(ClubId(number)).longName == name:
      return some(ClubId(number))
  none(ClubId)

proc isAwayWithCountry*(permits: Permits; id: PlayerId): bool =
  ## Is he with his national team now?
  let memory = permits.memory
  permits.refresh(id, none(CompetitionId))
  let player = permits.game.players[id]
  let country = player.nation.get
  let under21 = if player.callUp == inUnder21Team: permits.findUnder21(country) else: none(ClubId)
  for team in [under21.get(country), player.club.get]: permits.partial.refresh(team)
  let division = permits.game.clubs[player.club.get].division
  if division.isSome: permits.partial.refresh(division.get)
  permits.game.isAwayWithCountry(id, under21,
    proc (date: Date; club: Option[ClubId]): seq[Fixture] = memory.readFixtures(date, club))

# --- Permits bridge ---
# Whether players are there for a match, in the place of the original's routines.

const
  (cupTiedAnswer, justMovedAnswer) = (1'i32, 2'i32)
  noCompetition = -1

func readCompetition(registers: Registers; register: Register): int =
  int(cast[int8](registers[register] and 0xFF))

proc permitPlayers*(computer: Computer) =
  ## Take over from now on. `eax` is the player.
  let permits = newPermits(computer.memory)
  template player: PlayerId = PlayerId(registers.readShort(eax))
  computer.standInFor(isAwayAt, proc (computer: Computer; registers: Registers): int32 =
    int32(permits.isAwayWithCountry(player)))
  computer.standInFor(findCupBarAt, proc (computer: Computer; registers: Registers): int32 =
    let competition = CompetitionId(registers.readCompetition(ebx))
    let bar = permits.findCupBar(player, ClubId(registers.readShort(edx)), competition)
    if bar == some(cupTied): cupTiedAnswer
    elif bar == some(justMoved): justMovedAnswer
    else: 0'i32)
  computer.standInFor(findBanAt, proc (computer: Computer; registers: Registers): int32 =
    let number = registers.readCompetition(edx)
    let competition = if number == noCompetition: none(CompetitionId)
                      else: some(CompetitionId(number))
    int32(ord(permits.findBan(player, competition))))

# --- New players bridge ---
# Teams with too few players, filled up in the place of the original's routine.

const
  fillUpAt* = 0x65DB0'u32
  isFilledAt = 0xA0572C'u32.listed ## a byte for each team
  markAt = 0x28'u32
  mostNew = 40 ## for one team
  freshParts = [(0x0D, 1), (0x8D, 50), (0xC9, 1), (0x102, 0x60)] ## where a new player has zeros
  levelNowAt = 0x22'u32
  (askingPriceAt, unknownC4At) = (0x7A'u32, 0xC4'u32)

func recordOf(id: PlayerId): Address = playersAt + Address(int(id) * playerSize)

func findSpareIds(memory: OriginalMemory; playerCount: int): seq[PlayerId] =
  result = @[]
  for number in playerCount ..< mostPlayers:
    if result.len == mostNew: return
    if not memory.isUsed(PlayerId(number)): result.add PlayerId(number)

proc writeNewPlayer(memory: OriginalMemory; newPlayer: NewPlayer) =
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
  memory.markUsed(newPlayer.id, true)
  # The original wants to change this in the new player, but always does so in the first one after
  # the list of real players.
  let spare = PlayerId(memory.countPlayers).recordOf
  memory.write(spare + askingPriceAt, 1.0)
  memory.write(spare + unknownC4At, 1'u8)

proc canPlayToday(computer: Computer; partial: PartialGame; match: Match; club: ClubId;
                  id: PlayerId): bool =
  ## Can a player of the team play in today's match, for all that is known before it?
  template game: untyped = partial.game
  partial.refresh(game.players[id].nation.get)
  let competition = match.competition.get
  let permits = computer.memory.newPermits
  game.canStandIn(id, club, match, permits.findCupBar(id, club, competition),
                  permits.findBan(id, some(competition)))

proc refreshFor(partial: PartialGame; memory: OriginalMemory; id: ClubId; spareIds: seq[PlayerId]) =
  ## All that has to be known to fill up a team.
  partial.refreshFacts
  for number in 0 ..< memory.countPlayers: partial.refreshBasics(PlayerId(number))
  for spare in spareIds: partial.refreshBasics(spare)
  partial.refreshTeam(id)

proc writeFilling(memory: OriginalMemory; game: Game; filling: Filling; playerCount: int) =
  ## Store who is new, and who belongs to the team.
  for number in 0 ..< playerCount:
    memory.write(PlayerId(number).recordOf + markAt, uint8(game.players[PlayerId(number)].isMarked))
  for newPlayer in filling.newPlayers: memory.writeNewPlayer(newPlayer)
  memory.writeClub(filling.club, game.clubs[filling.club])

proc fillUp(computer: Computer; partial: PartialGame; id: ClubId; isForMatch: bool) =
  ## Do all that the original's routine does for a team.
  let memory = computer.memory
  let surroundings = Surroundings(
    listNames: proc (): seq[KnownName] = memory.readNames,
    homes: memory.readHomes, playerCount: memory.countPlayers,
    spell: proc (place: int): string = memory.readText(memory.readNameText(place)))
  var filling = Filling(club: id, spareIds: memory.findSpareIds(surroundings.playerCount))
  partial.refreshFor(memory, id, filling.spareIds)
  partial.game.fillSquad(filling, surroundings)
  memory.writeFilling(partial.game, filling, surroundings.playerCount)
  let match = memory.readMatch
  if isForMatch: partial.refresh(match.competition.get)
  proc canPlay(player: PlayerId): bool =
    if isForMatch: computer.canPlayToday(partial, match, id, player)
    else: partial.game.players[player].daysInjured == 0
  partial.game.fillTeam(filling, canPlay, surroundings)
  memory.writeFilling(partial.game, filling, surroundings.playerCount)
  for i in 1 .. filling.attempts + ord(high(NameKind)): computer.restartRandom

proc sendAway(computer: Computer; partial: PartialGame; id: ClubId) =
  ## Let a team go on with nobody but its own players.
  let memory = computer.memory
  partial.refreshTeam(id)
  for player in partial.game.sendGuestsAway(id, memory.countPlayers):
    memory.markUsed(player, false)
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
  computer.standInFor(fillUpAt, proc (computer: Computer; registers: Registers) =
    computer.fillUpTeam(ClubId(registers.readShort(eax)),
                        isForMatch = (registers[edx] and 0xFF) != 0))
  computer.standInFor(sendAwayAt, proc (computer: Computer; registers: Registers) =
    computer.sendGuestsAway(ClubId(registers.readShort(eax))))
