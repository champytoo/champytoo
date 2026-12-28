## The program's own course from day to day, in the place of the original's main routine.

import mode/football_year
import original_saves/[addresses, original_memory]
import ui/display
import computer, original_year_office, processor, stand_ins

const
  mainBegunAt = 0x10017'u32 ## the main routine has made room for what it remembers
  automaticGames = ["auto", "eng", "sco", "ita", "ger", "fra", "spa", "hol", "bel", "por"]
  outputToFile = "diag"

proc readOpening(computer: Computer): Opening =
  ## The words behind the name of the program. `eax` counts them all, `edx` has where they are.
  let memory = computer.memory
  let list = computer.processor[edx]
  result = Opening()
  for number in 1 ..< int(computer.processor[eax]):
    let word = memory.readText(memory.read(list + uint32(4 * number), Address))
    if word in automaticGames: result.isAutomatic = true
    if word == outputToFile: result.keepsOutput = true

proc liveOn(computer: Computer; office: YearOffice; done: DayStep; place: Address) =
  computer.takeOverAt(place, proc () = office.goOn(done))

proc runYears*(computer: Computer; display: Display) =
  ## Take over from the start of the program on.
  let office = computer.newYearOffice(display)
  computer.takeOverAt(mainBegunAt, proc () = office.open(computer.readOpening))
  computer.takeOverAt(startedAt, proc () =
    office.goOnAfterStart(isSavedGame = (computer.processor[eax] and 0xFF) == 1))
  for step, place in office.returns: computer.liveOn(office, step, place)
