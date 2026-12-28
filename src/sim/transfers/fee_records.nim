## The dearest transfers of clubs, countries and the world.

import ../games
import transfers

type
  BrokenRecord* = enum
    ## The best record that a transfer has broken.
    noRecord, clubRecord, nationalRecord, worldRecord
  PlayerNames* = tuple[first, second: int]
    ## The names of a player as places in the lists of names, which stay when he has retired.

func replace(record: var FeeRecord; transfer: Transfer; names: PlayerNames; otherClub: ClubId;
             newClub: Option[ClubId]) =
  record = FeeRecord(date: some(transfer.date), firstName: names.first, secondName: names.second,
                     otherClub: some(otherClub), newClub: newClub, fee: transfer.fee,
                     tribunals: ord(transfer.isByTribunal), exchanges: transfer.exchanges)

func breakRecords*(game: var Game; transfer: Transfer; names: PlayerNames): BrokenRecord =
  ## Note a transfer wherever it is the dearest. A record of a club or country counts as broken only
  ## if nothing before the game began was dearer.
  let country = game.clubs[transfer.newClub].nation
  template sale: untyped = game.clubs[transfer.oldClub].dearestSale
  template buyer: untyped = game.clubs[transfer.newClub]
  template nation: untyped = game.clubs[country.get]
  if transfer.fee > sale.fee: sale.replace(transfer, names, transfer.newClub, sale.newClub)
  result = noRecord
  if transfer.fee > buyer.dearestPurchase.fee:
    buyer.dearestPurchase.replace(transfer, names, transfer.oldClub, buyer.dearestPurchase.newClub)
    if transfer.fee > buyer.transferRecord: result = clubRecord
  if country.isSome and transfer.fee > nation.dearestPurchase.fee:
    nation.dearestPurchase.replace(transfer, names, transfer.oldClub, some(transfer.newClub))
    if transfer.fee > nation.transferRecord: result = nationalRecord
  if transfer.fee > game.dearestTransfer.fee:
    game.dearestTransfer.replace(transfer, names, transfer.oldClub, some(transfer.newClub))
    result = worldRecord
