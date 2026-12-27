## Arranging matches by the port's rules, in the place of the original's routines.

import std/options
import ../io/texts
import ../mode/arranging
import ../sim/[fixtures, games]
import ../ui/display
import computer, guest_memory, original_fixture_office, processor, stand_ins

const
  arrangeAt* = 0x411B8'u32
  firstYear = 1900

func readArrangement(memory: GuestMemory; registers: Registers): Arrangement =
  ## The registers have the day, the month and the year, then the day of the limit; the rest is on
  ## the stack.
  func argument(number: int): uint32 =
    memory.read(registers[esp] + uint32(4 * number), uint32)
  func small(number: uint32): int = int(cast[int8](number and 0xFF))
  func club(number: uint32): ClubId = ClubId(cast[int16](number and 0xFFFF))
  result = Arrangement(
    proposal: Proposal(competition: CompetitionId(small(argument(2))), round: small(argument(3)),
                       teams: [club(argument(4)), club(argument(5))]),
    start: Date(day: small(registers[eax]), month: small(registers[edx]),
                year: firstYear + int(registers[ebx] and 0xFF)),
    direction: (if small(argument(6)) > 0: forward else: backward),
    reason: memory.readText(argument(7)).decode)
  let limitDay = small(registers[ecx])
  if limitDay != 0:
    result.limit = some(Date(day: limitDay, month: small(argument(1)), year: result.start.year))

proc arrangeMatches*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = computer.newFixtureOffice
  computer.standInFor(arrangeAt, stackArguments = 7,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    office.begin
    office.arrange(display, computer.memory.readArrangement(registers)))
