## What follows from a match, by the port in the place of the original's routine for it.

import io/meanings
import mode/[competition_office, match_results]
import original_saves/[match_reader, original_memory]
import sim/[games, prizes]
import ui/display
import computer, original_competition_office, processor, stand_ins

const
  settleAt* = 0x2401C'u32
  payAt* = 0x33E6C'u32
  payStack = 7 ## how many arguments of four bytes it gets there

func readPrize(memory: OriginalMemory; registers: Registers): Prize =
  func number(place: int): int = int(memory.read(registers[esp] + uint32(4 * place), int8))
  let (amount, competition) = (memory.read(registers[esp] + 4, float64), CompetitionId(number(4)))
  let reason = number(3).meaning(PrizeReason)
  case reason
  of reachedRound:
    Prize(amount: amount, competition: competition, reason: reason, round: number(5))
  of wonPoints:
    Prize(amount: amount, competition: competition, reason: reason, points: number(6),
          matchRound: number(5))
  of finishedAt:
    Prize(amount: amount, competition: competition, reason: reason, place: number(7))
  of sharedTitle, wonTitle: Prize(amount: amount, competition: competition, reason: reason)

proc settleMatches*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = computer.newCompetitionOffice
  computer.standInFor(settleAt, proc (computer: Computer; registers: Registers) =
    office.begin
    office.settle(display, computer.memory.readMatch))
  computer.standInFor(payAt, stackArguments = payStack,
                      standIn = proc (computer: Computer; registers: Registers) =
    office.begin
    office.pay(display, ClubId(registers.readShort(eax)), computer.memory.readPrize(registers)))
