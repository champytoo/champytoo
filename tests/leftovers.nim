## What the original leaves behind the end of its lists. It means nothing: whoever makes a list
## longer writes everything that is read of the new item. So both may have something else there. The
## same goes for marks that are taken away before each use, and for the last digit of a fraction.

import host/[guest_memory, layout, live_game]
import sim/games

type Row = object
  ## Items of the same kind one behind the other.
  start: Address
  size, most: int
  count: int ## how many of them are used

const
  deals = Row(start: 0xA08168'u32, size: 0x341, most: 200)
  dealCountAt = 0xA3AF24'u32
  (bidsAt, bidCountAt) = (0x7'u32, 0x340'u32) ## in a deal
  (exchangesAt, exchangeCountAt) = (0x10'u32, 0xF'u32) ## in a bid

func place(row: Row; number: int): Address = row.start + uint32(number * row.size)

proc clearRest(memory: GuestMemory; row: Row) =
  let rest = (row.most - row.count) * row.size
  if rest > 0: zeroMem(memory.place(row.place(row.count).listed, rest), rest)

proc clearUnusedDeals*(memory: GuestMemory) =
  ## Forget the deals about players that are over, with their bids and exchanges.
  func countAt(place: Address): int = int(memory.read(place.listed, uint8))
  var used = deals
  used.count = int(memory.read(dealCountAt.listed, int16))
  memory.clearRest(used)
  for number in 0 ..< used.count:
    let deal = used.place(number)
    let bids = Row(start: deal + bidsAt, size: 0xA5, most: 5, count: countAt(deal + bidCountAt))
    memory.clearRest(bids)
    for i in 0 ..< bids.count:
      let bid = bids.place(i)
      memory.clearRest(Row(start: bid + exchangesAt, size: 0x27, most: 3,
                           count: countAt(bid + exchangeCountAt)))

proc clearUnusedFlags*(memory: GuestMemory) =
  ## Make equal what means the same: in the career in memory, any number says that a tribunal set
  ## the fee. And nothing reads the last byte of a player's contract, which is copied with it.
  const
    (careerAt, seasons, seasonSize, tribunalAt) = (0x19DB78'u32, 30, 24, 13)
    (contractEndAt, playerSize, playerCountAt) = (0x1F3E3E'u32, 0x168, 0xA3AF32'u32)
  for season in 0 ..< seasons:
    let place = listed(careerAt + uint32(season * seasonSize + tribunalAt))
    if memory.read(place, uint8) != 0: memory.write(place, 1'u8)
  for player in 0 ..< int(memory.read(playerCountAt.listed, int16)):
    memory.write(listed(contractEndAt + uint32(player * playerSize)), 0'u8)

proc clearMarks*(memory: GuestMemory) =
  ## Forget which clubs had their turn, in plans, draws or news. Everybody who marks clubs first
  ## takes all marks away.
  const markAt = 0x32'u32 ## in a club's record
  for number in 0 ..< memory.countClubs:
    memory.write(ClubId(number).placeOf.address + markAt, 0'i16)

proc forgiveRounding*(original, port: GuestMemory) =
  ## The original keeps more digits of a number while it works out the most that a club can pay a
  ## player, or what it asks for him, so that the last one of the result, of about sixteen, can be
  ## another. From week to week it builds on that. It counts as the same.
  const (wageLimitAt, askingPriceAt, rounding) = (0x5F'u32, 0x7A'u32, 1e-14)
  proc forgive(place: Address) =
    let expected = original.read(place, float64)
    if abs(port.read(place, float64) - expected) <= abs(expected) * rounding:
      port.write(place, expected)
  for number in 0 ..< original.countClubs:
    forgive(ClubId(number).placeOf.address + wageLimitAt)
  for number in 0 ..< original.countPlayers:
    forgive(PlayerId(number).placeOf.address + askingPriceAt)
