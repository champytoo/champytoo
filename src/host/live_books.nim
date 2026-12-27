## What the original still writes down when a player moves: his career, those of managers and the
## list of transfers.

import std/options
import ../io/[layouts, records]
import ../sim/[market, moves, random]
import ../ui/move_news
import computer, fraction_calls, guest_memory, layout, live_game, live_random, match_names,
    messages, processor

type Teller = enum
  ## What is told in the career of a manager.
  hasSold = 11, hasBought = 12

const
  loadCareerAt = 0x3C65C'u32
  saveCareerAt = 0x3C6E8'u32
  noteSeasonAt = 0x659AC'u32
  countSeasonAt = 0x65C80'u32 ## for a club
  noteInCareerAt = 0x4EEC8'u32 ## of a manager
  findEntrantAt = 0x321F0'u32
  everyCompetition = -1
  inExchange = -1 ## in place of whether a tribunal set the fee
  eligibilitiesAt = 0x8D'u32 ## in a player's record
  contractAt = 0xA3BCB8'u32.listed ## that a player signs
  contractSize = 0x1B

func readEligibilities(memory: GuestMemory; id: PlayerId): Eligibilities =
  for i, own in result.mpairs:
    own = Eligibility(memory.read(id.placeOf.address + eligibilitiesAt + Address(i), uint8))

proc writeEligibilities(memory: GuestMemory; id: PlayerId; own: Eligibilities) =
  for i, eligibility in own:
    memory.write(id.placeOf.address + eligibilitiesAt + Address(i), uint8(ord(eligibility)))

func readSignedContract*(memory: GuestMemory): Contract =
  ## The contract that a player signs now.
  openRecord(memory.place(contractAt, contractSize), contractSize, isWriting = false)
    .exchange(result)

proc openCareer(computer: Computer; id: PlayerId) =
  computer.call(loadCareerAt, {eax: computer.memory.readSlot, edx: int(id)})
  computer.call(noteSeasonAt, {eax: int(id), edx: 0, ebx: 0}, 0, 0, 0, 0)

proc noteTeam(computer: Computer; market: var Market; id: PlayerId; team: ClubId;
              arrival: Option[Arrival]) =
  let memory = computer.memory
  memory.writePlayer(id, market.game.players[id])
  let how = arrival.get(Arrival())
  let origin = if how.isInExchange: inExchange else: ord(how.isByTribunal)
  let fee = how.fee.halves
  computer.call(noteSeasonAt, {eax: int(id), edx: ord(arrival.isSome), ebx: ord(how.kind)},
                fee[0], fee[1], origin, how.exchanges)
  computer.call(countSeasonAt, {eax: int(id), edx: int(team), ebx: everyCompetition})
  memory.refresh(id, market.game.players[id])

proc readNames(computer: Computer; id: PlayerId): PlayerNames =
  let (first, family) = computer.findNameNumbers(id)
  (int(first), int(family))

proc findCups(computer: Computer; market: Market; club: ClubId): EuropeanCups =
  for number in 0 .. high(Eligibilities):
    let cup = CompetitionId(number)
    if number < market.game.competitions.len and
        market.game.competitions[cup].kind == european and
        (computer.call(findEntrantAt, {eax: number, edx: int(club)}) and 0xFF) != 0:
      result.incl number

proc tellManager(computer: Computer; transfer: Transfer; names: PlayerNames; club, other: ClubId;
                 teller: Teller) =
  var arguments = @[int(club), ord(teller)]
  for number in [float(names.first), float(names.second), float(other), float(ord(transfer.kind)),
                 transfer.fee, float(ord(transfer.isByTribunal)), float(transfer.exchanges)]:
    arguments.add number.halves
  computer.call(noteInCareerAt, noRegisters, arguments)

proc tellManagers(computer: Computer; market: Market; transfer: Transfer; names: PlayerNames;
                  directions: set[Direction]) =
  let (oldClub, newClub) = (transfer.oldClub, transfer.newClub)
  if playersOut in directions and market.club(oldClub).manager.isSome:
    computer.tellManager(transfer, names, oldClub, newClub, hasSold)
  if playersIn in directions and market.club(newClub).manager.isSome:
    computer.tellManager(transfer, names, newClub, oldClub, hasBought)

func openBooks*(computer: Computer): Books =
  ## All of it. The rules see only that the market changes.
  template quietly(action: untyped) =
    {.cast(noSideEffect).}: action
  let memory = computer.memory
  Books(
    openCareer: proc (market: var Market; id: PlayerId) = quietly: computer.openCareer(id),
    noteTeam: proc (market: var Market; id: PlayerId; team: ClubId; arrival: Option[Arrival]) =
      quietly: computer.noteTeam(market, id, team, arrival),
    closeCareer: proc (id: PlayerId) =
      quietly: discard computer.call(saveCareerAt, {eax: memory.readSlot, edx: int(id)}),
    readNames: proc (id: PlayerId): PlayerNames = quietly: result = computer.readNames(id),
    findCups: proc (market: Market; club: ClubId): EuropeanCups =
      quietly: result = computer.findCups(market, club),
    readEligibilities: proc (id: PlayerId): Eligibilities =
      memory.readEligibilities(id),
    storeEligibilities: proc (id: PlayerId; own: Eligibilities) =
      quietly: memory.writeEligibilities(id, own),
    listTransfer: proc (market: Market; transfer: Transfer): bool =
      quietly: result = memory.addTransfer(transfer, market.game.weekday),
    tellManagers: proc (market: Market; transfer: Transfer; names: PlayerNames;
                        directions: set[Direction]) =
      quietly: computer.tellManagers(market, transfer, names, directions),
    tell: proc (market: var Market; news: MoveNews; random: var Random) =
      quietly:
        memory.writeRandom(random)
        computer.showMessage(memory.readGame.describeMove(news))
        random = memory.readRandom)
