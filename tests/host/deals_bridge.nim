## The pages on which people deal with players, in the place of the original's.

import io/meanings
import mode/[bid_answers, bid_decision, deal_days, other_player, own_player, transfer_office]
import original_saves/[addresses, game_reader, original_memory]
import ui/display
import sim/[bugs, games, transfer_windows]
import computer, live_market, live_office, processor, stand_ins

const
  decideAboutPlayerAt* = 0x7D4A4'u32
  decideAboutOtherAt* = 0x7C708'u32
  decideAboutBidAt* = 0x89200'u32
  answerBidAt* = 0x88884'u32
  passDayOfDealsAt* = 0x7C590'u32
  countBidIntervalAt* = 0x81A5C'u32
  isDealing = 0xA4495D'u32.listed ## whether one of these pages is open

proc countBidIntervals(computer: Computer) =
  ## Answer how often clubs bid, for a country and a day, month and year.
  computer.standInFor(countBidIntervalAt, proc (computer: Computer; registers: Registers): int32 =
    func part(register: Register): int = int(registers[register] and 0xFF)
    var game: Game
    computer.memory.readFacts(game)
    let date = Date(day: edx.part, month: ebx.part, year: 1900 + ecx.part)
    int32(game.countBidInterval(ClubId(registers.readShort(eax)), date)))

proc showDeals*(live: LiveMarket; display: Display; keptBugs: set[Bug]) =
  ## Take over all of them.
  let computer = live.computer
  template takeOver(listing: Address; action: untyped) =
    computer.standInFor(listing, proc (computer: Computer; registers {.inject.}: Registers): int32 =
      let office {.inject.} = live.newTransferOffice(keptBugs)
      action
      0)
  template whileDealing(action: untyped) =
    computer.memory.write(isDealing, 1'u8)
    action
    computer.memory.write(isDealing, 0'u8)
  computer.countBidIntervals
  takeOver(decideAboutPlayerAt):
    whileDealing: display.decideAboutPlayer(office, PlayerId(registers.readShort(eax)))
  takeOver(decideAboutOtherAt):
    whileDealing: display.decideAboutOther(office, PlayerId(registers.readShort(eax)),
                                           ClubId(registers.readShort(edx)))
  takeOver(passDayOfDealsAt):
    whileDealing: display.passDayOfDeals(office)
  func place(registers: Registers): BidPlace =
    BidPlace(deal: registers.readShort(eax), bid: int(registers[edx] and 0xFF))
  func moment(registers: Registers): BidMoment = registers.readByte(ebx).meaning(BidMoment)
  takeOver(decideAboutBidAt):
    display.decideAboutBid(office, registers.place, registers.moment)
  takeOver(answerBidAt):
    display.letClubAnswer(office, registers.place, registers.moment)
