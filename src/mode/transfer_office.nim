## What goes on behind the pages on which people deal with players: the game that they read and
## change, and the rules that are not in `sim/` yet.
##
## As long as the original is there, it does all this.

import ../sim/[deals, games, other_players, random, teams]
export deals, games, other_players, teams

type
  TransferOffice* = ref object of RootObj
    # Bugs of the original:
    keepsCancelledOffers*: bool ## leaving the page of a bid that is adjusted keeps the changes
    cutsBosmanNews*: bool ## the news that a player goes for nothing does not say who and where
    namesWrongClub*: bool ## the players whom a club would exchange are said to be the other one's

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is in the transfer office")

method readGame*(office: TransferOffice): Game {.base, gcsafe.} =
  ## The game as it is now.
  fail()

method readPriceLevel*(office: TransferOffice): float {.base, gcsafe.} =
  ## How much dearer everything is than when the game began.
  fail()

method storePlayer*(office: TransferOffice; id: PlayerId; player: Player) {.base, gcsafe.} =
  ## Keep what was changed in a player. The same for a club below.
  fail()

method storeClub*(office: TransferOffice; id: ClubId; club: Club) {.base, gcsafe.} = fail()

method readDeals*(office: TransferOffice): seq[Deal] {.base, gcsafe.} =
  ## All deals that are going on.
  fail()

method storeDeal*(office: TransferOffice; number: int; deal: Deal) {.base, gcsafe.} =
  ## Keep what was changed in a deal, or one more with the next number.
  fail()

method readDeal*(office: TransferOffice; number: int): Deal {.base, gcsafe.} =
  ## One of them.
  fail()

method countDeals*(office: TransferOffice): int {.base, gcsafe.} = fail()

method dropFinishedBids*(office: TransferOffice; deal: int): bool {.base, gcsafe, discardable.} =
  ## Take the bids that are not active any more out of a deal, and the deal away if none is left.
  ## Returns whether it goes on.
  fail()

method readRandom*(office: TransferOffice): Random {.base, gcsafe.} =
  ## Where chance is.
  fail()

method storeRandom*(office: TransferOffice; random: Random) {.base, gcsafe.} = fail()

method estimateWorth*(office: TransferOffice; player: PlayerId;
                      buyer = none(ClubId)): float {.base, gcsafe.} =
  ## What a player is worth in pounds, to anybody or to a certain club.
  fail()

method askPrice*(office: TransferOffice; player: PlayerId; buyer: ClubId): float
    {.base, gcsafe.} =
  ## What his club wants for a player if this one buys him.
  fail()

method findStanding*(office: TransferOffice; club: ClubId; withFunds: bool): int {.base, gcsafe.} =
  ## How good a club is, up to 200, also by what it can spend or not.
  fail()

method countFunds*(office: TransferOffice; club: ClubId): float {.base, gcsafe.} =
  ## How much a club can spend.
  fail()

method limitWage*(office: TransferOffice; club: ClubId; player: PlayerId): float
    {.base, gcsafe.} =
  ## What a club would pay such a player for a week, before it knows what he wants.
  fail()

method demandContract*(office: TransferOffice; player: PlayerId; club: ClubId;
                       isNewClub: bool): Contract {.base, gcsafe.} =
  ## What a player wants from a club.
  fail()

method findHindrance*(office: TransferOffice; team: ClubId; player: PlayerId; isLoan: bool;
                      replaces = none(PlayerId)): Hindrance {.base, gcsafe.} =
  ## Can a club begin talks about a player, whom it wants in the place of another one?
  fail()

method askSeller*(office: TransferOffice; player: PlayerId; buyer: ClubId;
                  isLoan: bool): SellerView {.base, gcsafe.} =
  ## What his club says to one that would like to have a player.
  fail()

method wouldTalk*(office: TransferOffice; player: PlayerId; club: ClubId): bool {.base, gcsafe.} =
  ## Would a player think about joining a club?
  fail()

method wouldJoin*(office: TransferOffice; player: PlayerId; club: ClubId; isLoan: bool;
                  gain = 0): bool {.base, gcsafe.} =
  ## The same for one who has to be won over, whom so many points speak for the club already.
  fail()

method findLiking*(office: TransferOffice; player: PlayerId; club: ClubId): int {.base, gcsafe.} =
  ## How much more a player likes a club than its rank says, all things but the wage together.
  fail()

method hasEnough*(office: TransferOffice; player: PlayerId; club: ClubId;
                  contract: Contract): bool {.base, gcsafe.} =
  ## Would a player sign this contract with a new club?
  fail()

method offerByComputer*(office: TransferOffice; player: PlayerId; club: ClubId): Contract
    {.base, gcsafe.} =
  ## What a club that the computer leads offers a player who is to come.
  fail()

method askBoards*(office: TransferOffice; player: PlayerId; buyer: ClubId): BoardView
    {.base, gcsafe.} =
  ## What the boards say if a player goes to another club for nothing.
  fail()

method isFreeToJoin*(office: TransferOffice; player: PlayerId; club: ClubId): bool
    {.base, gcsafe.} =
  ## Does a clause in his contract let a player go to a club that is bigger?
  fail()

method answerBid*(office: TransferOffice; place: BidPlace; moment: BidMoment) {.base, gcsafe.} =
  ## Let a club that the computer leads decide about a bid, and tell the one who made it.
  fail()

method raiseBid*(office: TransferOffice; place: BidPlace): bool {.base, gcsafe.} =
  ## Let a club that the computer leads offer as much as the others. False if it does not want to.
  fail()

method askBoards*(office: TransferOffice; place: BidPlace; hasScolded: var bool): BoardView
    {.base, gcsafe.} =
  ## What the boards say about a bid that all others agree to. A board that refuses blames its
  ## manager, but only once for each deal.
  fail()

method transfer*(office: TransferOffice; place: BidPlace; rejected: string) {.base, gcsafe.} =
  ## Let the player join the club of a bid under his new contract, and tell the world, also which
  ## clubs he has rejected.
  fail()

method transferExchange*(office: TransferOffice; place: BidPlace; number: int; club: ClubId;
                         rejected: string) {.base, gcsafe.} =
  ## The same for a player whom that club gives for him, to the club that he was with.
  fail()

method beginLoan*(office: TransferOffice; player: PlayerId; club: ClubId) {.base, gcsafe.} =
  ## Send a player to another club for a while.
  fail()

method renewShortlist*(office: TransferOffice; club: ClubId) {.base, gcsafe.} =
  ## Let a club that the computer leads think anew about whom it needs.
  fail()

method endLoan*(office: TransferOffice; player: PlayerId) {.base, gcsafe.} =
  ## Send a player back to his own club.
  fail()

method addToShortlist*(office: TransferOffice; club: ClubId; player: PlayerId; place: int)
    {.base, gcsafe.} =
  fail()

method removeFromShortlist*(office: TransferOffice; club: ClubId; player: PlayerId)
    {.base, gcsafe.} =
  fail()

method stopGoingOn*(office: TransferOffice) {.base, gcsafe.} =
  ## Let the days not go by on their own any longer, because somebody has to act.
  fail()

method noteTime*(office: TransferOffice) {.base, gcsafe.} =
  ## The original looks at the clock here, for nothing. Where it only moves when looked at, the days
  ## go on in the same way only if the port does so too: some chances begin with the time.
  fail()

method changeMorale*(office: TransferOffice; player: PlayerId; change: int) {.base, gcsafe.} =
  ## Something makes a player more or less happy. How much is partly chance.
  fail()

method release*(office: TransferOffice; player: PlayerId) {.base, gcsafe.} =
  ## Let a player go for nothing.
  fail()

method move*(office: TransferOffice; player: PlayerId; club: ClubId) {.base, gcsafe.} =
  ## Send a player from his club to its reserves, or back.
  fail()
