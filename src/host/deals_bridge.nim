## The pages on which people deal with players, in the place of the original's.

import ../mode/[bid_decision, deal_days, other_player, own_player, transfer_office]
import ../ui/display
import computer, fixes, guest_memory, layout, original_office, processor, stand_ins

const
  decideAboutPlayerAt* = 0x7D4A4'u32
  decideAboutOtherAt* = 0x7C708'u32
  decideAboutBidAt* = 0x89200'u32
  passDayOfDealsAt* = 0x7C590'u32
  isDealing = 0xA4495D'u32.listed ## whether one of these pages is open

proc showDeals*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over all of them.
  template takeOver(listing: Address; action: untyped) =
    computer.standInFor(listing, proc (computer: Computer; registers {.inject.}: Registers): int32 =
      let office {.inject.} = computer.newTransferOffice(keptBugs)
      action
      0)
  template whileDealing(action: untyped) =
    computer.memory.write(isDealing, 1'u8)
    action
    computer.memory.write(isDealing, 0'u8)
  takeOver(decideAboutPlayerAt):
    whileDealing: display.decideAboutPlayer(office, PlayerId(registers.readShort(eax)))
  takeOver(decideAboutOtherAt):
    whileDealing: display.decideAboutOther(office, PlayerId(registers.readShort(eax)),
                                           ClubId(registers.readShort(edx)))
  takeOver(passDayOfDealsAt):
    whileDealing: display.passDayOfDeals(office)
  takeOver(decideAboutBidAt):
    display.decideAboutBid(office,
      BidPlace(deal: registers.readShort(eax), bid: int(registers[edx] and 0xFF)),
      BidMoment(registers[ebx] and 0xFF))
