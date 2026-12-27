## Do behind the port's pages for dealing with players what only the original can do so far.

import ../io/[layouts, records, texts]
import ../mode/transfer_office
import ../sim/[games, random]
import computer, fixes, fraction_calls, guest_memory, layout, live_deals, live_game,
    live_random, processor

type OriginalOffice = ref object of TransferOffice
  computer: Computer

const
  firstYear = 1900
  priceLevelAt = 0x8BC5C8'u32.listed
  worthOf = 0x8B8D8'u32
  standingOf = 0x7ABDC'u32
  budgetOf = 0x7B678'u32
  usualWageLimit = 0x8C6B4'u32
  demandedContract = 0x8CD74'u32
  demandAt = 0xA41EA0'u32.listed ## where that leaves its result
  contractSize = 0x1B
  nobody = -1
  findHindranceAt = 0x7FFD0'u32
  askSellerAt = 0x80344'u32
  askPlayerAt = 0x80EB0'u32
  askBoardsAt = 0x80930'u32
  unknownDeal = -1
  isFreeToJoinAt = 0x81E9C'u32
  answerBidAt = 0x88884'u32
  endLoanAt = 0x88454'u32
  raiseBidAt = 0x8237C'u32
  isBeaten = 1 ## it only makes up for what another club offers more
  favoriteOf = 0x81F50'u32
  rivalryOf = 0x82030'u32
  acceptsContract = 0x8E8EC'u32
  offerContractAt = 0x8E80C'u32
  newClub = 1
  givenContractAt = 0xA3BCB8'u32.listed ## what that has offered, or what a player signs
  scoldedAt = textPlace
  beginLoanAt = 0x8827C'u32
  renewShortlistAt = 0x7E574'u32
  addToShortlistAt = 0x7FC1C'u32
  forFirstEleven = 1
  removeFromShortlistAt = 0x7FCB8'u32
  isStopped = 0xA44961'u32.listed ## whether the days go by only when the player says so
  moraleOf = 0x685E8'u32
  releasePlayer = 0x88528'u32
  releasedClubAt = 0xA3AF48'u32.listed
  transferPlayer = 0x86FE0'u32
  withinClub = 4 ## the kind of a transfer without a fee
  inExchange = 0 ## the kind for a player who is a part of the price
  noTribunal = -1

proc newTransferOffice*(computer: Computer; keptBugs: set[Bug]): TransferOffice =
  OriginalOffice(computer: computer, keepsCancelledOffers: keptCancelledOffers in keptBugs,
                 cutsBosmanNews: cutBosmanNews in keptBugs,
                 namesWrongClub: wrongExchangeClub in keptBugs)

func lowByte(answer: int32): int8 = cast[int8](answer and 0xFF)
  ## What a routine has returned that returns one byte. And below one of two bytes.

func lowShort(answer: int32): int = int(cast[int16](answer and 0xFFFF))

func halves(amount: float): array[2, int] =
  ## A number with a fraction, as it is put on the stack.
  let parts = cast[array[2, int32]](amount)
  [int(parts[0]), int(parts[1])]

func number[Id](id: Option[Id]): int =
  ## How the original writes the number of something that may be missing.
  if id.isSome: int(id.get) else: nobody

proc clubOf(office: OriginalOffice; player: PlayerId): int =
  office.computer.memory.readPlayer(player).club.number

method readGame(office: OriginalOffice): Game = office.computer.memory.readGame

method readPriceLevel(office: OriginalOffice): float =
  office.computer.memory.read(priceLevelAt, float64)

method storePlayer(office: OriginalOffice; id: PlayerId; player: Player) =
  office.computer.memory.writePlayer(id, player)

method storeClub(office: OriginalOffice; id: ClubId; club: Club) =
  office.computer.memory.writeClub(id, club)

method readDeals(office: OriginalOffice): seq[Deal] = office.computer.memory.readDeals

method storeDeal(office: OriginalOffice; number: int; deal: Deal) =
  office.computer.memory.writeDeal(number, deal)

method readDeal(office: OriginalOffice; number: int): Deal =
  office.computer.memory.readDeal(number)

method countDeals(office: OriginalOffice): int = office.computer.memory.countDeals

method dropFinishedBids(office: OriginalOffice; deal: int): bool =
  office.computer.memory.dropFinishedBids(deal)

method readRandom(office: OriginalOffice): Random = office.computer.memory.readRandom

method storeRandom(office: OriginalOffice; random: Random) =
  office.computer.memory.writeRandom(random)

method estimateWorth(office: OriginalOffice; player: PlayerId; buyer: Option[ClubId]): float =
  office.computer.callForFraction(worthOf, {eax: int(player), edx: 0, ebx: buyer.number})

method askPrice(office: OriginalOffice; player: PlayerId; buyer: ClubId): float =
  office.computer.callForFraction(worthOf, {eax: int(player), edx: 1, ebx: int(buyer)})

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

method findHindrance(office: OriginalOffice; team: ClubId; player: PlayerId; isLoan: bool;
                     replaces: Option[PlayerId]): Hindrance =
  Hindrance(office.computer.call(findHindranceAt, {
    eax: int(team), edx: int(player), ebx: replaces.number,
    ecx: office.clubOf(player)}, ord(isLoan)).lowByte)

method askSeller(office: OriginalOffice; player: PlayerId; buyer: ClubId;
                 isLoan: bool): SellerView =
  SellerView(office.computer.call(askSellerAt, {
    eax: office.clubOf(player), edx: int(player), ebx: int(buyer), ecx: ord(isLoan)}, 0, 0).lowByte)

method wouldTalk(office: OriginalOffice; player: PlayerId; club: ClubId): bool =
  office.computer.call(askPlayerAt, {eax: int(player), edx: int(club), ebx: 0, ecx: 0},
                       1, 0).lowByte == 0

method wouldJoin(office: OriginalOffice; player: PlayerId; club: ClubId; isLoan: bool;
                 gain: int): bool =
  office.computer.call(askPlayerAt, {eax: int(player), edx: int(club), ebx: gain, ecx: ord(isLoan)},
                       0, 0).lowByte == 0

method findLiking(office: OriginalOffice; player: PlayerId; club: ClubId): int =
  let computer = office.computer
  computer.call(favoriteOf, {eax: int(club), edx: int(player)}).lowByte +
    computer.call(rivalryOf, {eax: int(club), edx: int(player),
                              ebx: office.clubOf(player)}).lowByte

method hasEnough(office: OriginalOffice; player: PlayerId; club: ClubId;
                 contract: Contract): bool =
  let wage = contract.wage.halves
  let endYear = contract.ends.get.year - firstYear
  office.computer.call(acceptsContract, {eax: int(player), edx: int(club)}, wage[0], wage[1],
                       endYear, newClub).lowByte != 0

proc openGivenContract(office: OriginalOffice; isWriting: bool): Record =
  openRecord(office.computer.memory.place(givenContractAt, contractSize), contractSize, isWriting)

method offerByComputer(office: OriginalOffice; player: PlayerId; club: ClubId): Contract =
  office.computer.call(offerContractAt, {eax: int(player), edx: int(club), ebx: newClub, ecx: 0}, 0)
  office.openGivenContract(isWriting = false).exchange(result)

method askBoards(office: OriginalOffice; player: PlayerId; buyer: ClubId): BoardView =
  office.computer.memory.write(textPlace, 0'u8)
  BoardView(office.computer.call(askBoardsAt, {
    eax: office.clubOf(player), edx: int(buyer), ebx: int(player)},
    0, 0, 0, unknownDeal, unknownDeal, int(textPlace)).lowByte)

method isFreeToJoin(office: OriginalOffice; player: PlayerId; club: ClubId): bool =
  office.computer.call(isFreeToJoinAt, {eax: int(player), edx: int(club)}).lowByte != 0

method answerBid(office: OriginalOffice; place: BidPlace; moment: BidMoment) =
  office.computer.call(answerBidAt, {eax: place.deal, edx: place.bid, ebx: ord(moment)})

method raiseBid(office: OriginalOffice; place: BidPlace): bool =
  office.computer.call(raiseBidAt, {eax: place.deal, edx: place.bid, ebx: isBeaten}).lowByte != 0

method askBoards(office: OriginalOffice; place: BidPlace; hasScolded: var bool): BoardView =
  let memory = office.computer.memory
  let deal = memory.readDeal(place.deal)
  let bid = deal.bids[place.bid]
  let cash = bid.cash.halves
  memory.write(scoldedAt, uint8(hasScolded))
  result = BoardView(office.computer.call(askBoardsAt, {
    eax: office.clubOf(deal.player), edx: int(bid.club), ebx: int(deal.player)},
    cash[0], cash[1], bid.exchanges.len, place.deal, place.bid, int(scoldedAt)).lowByte)
  hasScolded = memory.read(scoldedAt, uint8) != 0

proc sign(office: OriginalOffice; player: PlayerId; contract: Option[Contract]; club, kind: int;
          fee: float; tribunal: int; place: BidPlace; rejected: string) =
  let computer = office.computer
  let feeParts = fee.halves
  var signed = contract.get
  office.openGivenContract(isWriting = true).exchange(signed)
  computer.memory.writeBytes(messagePlace, rejected.encode & "\0")
  let exchangeCount = computer.memory.readDeal(place.deal).bids[place.bid].exchanges.len
  computer.call(transferPlayer, {eax: int(player), edx: club, ebx: kind}, feeParts[0], feeParts[1],
                tribunal, exchangeCount, place.deal, place.bid, int(messagePlace))

method transfer(office: OriginalOffice; place: BidPlace; rejected: string) =
  let deal = office.readDeal(place.deal)
  let bid = deal.bids[place.bid]
  office.sign(deal.player, bid.contract, int(bid.club), ord(bid.kind), bid.value,
              ord(bid.isForced), place, rejected)

method transferExchange(office: OriginalOffice; place: BidPlace; number: int; club: ClubId;
                        rejected: string) =
  let exchange = office.readDeal(place.deal).bids[place.bid].exchanges[number]
  office.sign(exchange.player, exchange.contract, int(club), inExchange, exchange.worth,
              noTribunal, place, rejected)

method beginLoan(office: OriginalOffice; player: PlayerId; club: ClubId) =
  office.computer.call(beginLoanAt, {eax: int(player), edx: int(club)})

method renewShortlist(office: OriginalOffice; club: ClubId) =
  office.computer.call(renewShortlistAt, {eax: int(club), edx: 0})

method endLoan(office: OriginalOffice; player: PlayerId) =
  office.computer.call(endLoanAt, {eax: int(player)})

method addToShortlist(office: OriginalOffice; club: ClubId; player: PlayerId; place: int) =
  office.computer.call(addToShortlistAt, {eax: int(club), edx: int(player), ebx: nobody,
                                          ecx: forFirstEleven}, place)

method removeFromShortlist(office: OriginalOffice; club: ClubId; player: PlayerId) =
  office.computer.call(removeFromShortlistAt, {eax: int(club), edx: int(player), ebx: 0})

method stopGoingOn(office: OriginalOffice) = office.computer.memory.write(isStopped, 1'u8)

method changeMorale(office: OriginalOffice; player: PlayerId; change: int) =
  office.computer.call(moraleOf, {eax: int(player), edx: change})

method release(office: OriginalOffice; player: PlayerId) =
  let club = int(office.computer.memory.read(releasedClubAt, int16))
  office.computer.call(releasePlayer, {eax: int(player), edx: club})

method move(office: OriginalOffice; player: PlayerId; club: ClubId) =
  office.computer.memory.writeBytes(messagePlace, "\0")
  office.computer.call(transferPlayer, {eax: int(player), edx: int(club), ebx: withinClub},
                       0, 0, 0, 0, 0, 0, int(messagePlace))
