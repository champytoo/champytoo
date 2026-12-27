## What goes on behind the pages on which people deal with players: the game that they read and
## change, and the rules that are not in `sim/` yet.
##
## As long as the original is there, it does all this.

import ../sim/games

type TransferOffice* = ref object of RootObj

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

method estimateWorth*(office: TransferOffice; player: PlayerId): float {.base, gcsafe.} =
  ## What a player is worth in pounds, without thinking of a certain buyer.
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

method hasRoomInReserves*(office: TransferOffice; player: PlayerId): bool {.base, gcsafe.} =
  ## Can his club send a player to its reserves?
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
