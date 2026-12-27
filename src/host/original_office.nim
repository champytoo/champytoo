## Do behind the port's pages for dealing with players what only the original can do so far.

import ../io/[layouts, records]
import ../mode/transfer_office
import ../sim/games
import computer, fraction_calls, guest_memory, layout, live_game, processor

type OriginalOffice = ref object of TransferOffice
  computer: Computer

const
  priceLevelAt = 0x8BC5C8'u32.listed
  worthOf = 0x8B8D8'u32
  anyClub = -1
  standingOf = 0x7ABDC'u32
  budgetOf = 0x7B678'u32
  usualWageLimit = 0x8C6B4'u32
  demandedContract = 0x8CD74'u32
  demandAt = 0xA41EA0'u32.listed ## where that leaves its result
  contractSize = 0x1B
  askBoard = 0x80930'u32
  unknownDeal = -1
  moraleOf = 0x685E8'u32
  releasePlayer = 0x88528'u32
  releasedClubAt = 0xA3AF48'u32.listed
  transferPlayer = 0x86FE0'u32
  withinClub = 4 ## the kind of a transfer without a fee
  isSilent = 1

proc newTransferOffice*(computer: Computer): TransferOffice = OriginalOffice(computer: computer)

func lowByte(answer: int32): int8 = cast[int8](answer and 0xFF)
  ## What a routine has returned that returns one byte. And here one of two bytes.

func lowShort(answer: int32): int = int(cast[int16](answer and 0xFFFF))

method readGame(office: OriginalOffice): Game = office.computer.memory.readGame

method readPriceLevel(office: OriginalOffice): float =
  office.computer.memory.read(priceLevelAt, float64)

method storePlayer(office: OriginalOffice; id: PlayerId; player: Player) =
  office.computer.memory.writePlayer(id, player)

method storeClub(office: OriginalOffice; id: ClubId; club: Club) =
  office.computer.memory.writeClub(id, club)

method estimateWorth(office: OriginalOffice; player: PlayerId): float =
  office.computer.callForFraction(worthOf, {eax: int(player), edx: 0, ebx: anyClub})

method findStanding(office: OriginalOffice; club: ClubId; withFunds: bool): int =
  office.computer.call(standingOf, {eax: int(club), edx: ord(withFunds), ebx: 0}).lowShort

method countFunds(office: OriginalOffice; club: ClubId): float =
  office.computer.callForFraction(budgetOf, {eax: int(club)})

method limitWage(office: OriginalOffice; club: ClubId; player: PlayerId): float =
  office.computer.callForFraction(usualWageLimit, {eax: int(club), edx: int(player)})

method demandContract(office: OriginalOffice; player: PlayerId; club: ClubId;
                      isNewClub: bool): Contract =
  let computer = office.computer
  computer.call(demandedContract, {eax: int(player), edx: int(club), ebx: ord(isNewClub), ecx: 0})
  openRecord(computer.memory.place(demandAt, contractSize), contractSize, isWriting = false)
    .exchange(result)

method hasRoomInReserves(office: OriginalOffice; player: PlayerId): bool =
  let memory = office.computer.memory
  let club = memory.readPlayer(player).club.get
  let reserves = memory.readClub(club).reserves
  if reserves.isNone: return false
  memory.write(textPlace, 0'u8)
  office.computer.call(askBoard, {eax: int(club), edx: int(reserves.get), ebx: int(player)},
                       0, 0, 0, unknownDeal, unknownDeal, int(textPlace)).lowByte == 0

method changeMorale(office: OriginalOffice; player: PlayerId; change: int) =
  office.computer.call(moraleOf, {eax: int(player), edx: change})

method release(office: OriginalOffice; player: PlayerId) =
  let club = int(office.computer.memory.read(releasedClubAt, int16))
  office.computer.call(releasePlayer, {eax: int(player), edx: club})

method move(office: OriginalOffice; player: PlayerId; club: ClubId) =
  office.computer.memory.writeBytes(messagePlace, "\0")
  office.computer.call(transferPlayer, {eax: int(player), edx: int(club), ebx: withinClub,
                                        ecx: isSilent}, 0, 0, 0, 0, 0, 0, 0, int(messagePlace))
