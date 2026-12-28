## Small questions about clubs that the original asks of the port, against its own answers.

import std/sequtils
import host/[computer, led_teams, processor]
import original_saves/[addresses, original_memory]
import pairs, states, suites

const
  isOnHoliday = 0x18CDC2'u32.listed
  noteForm = 0x7A020'u32
  countLedTeams = 0x7A258'u32

suite "small questions about clubs":
  test "have the original's answers":
    var pair = newPair(severalManagers)
    pair.doBoth(proc (computer: Computer): seq[Note] =
      let memory = computer.memory
      memory.write(isOnHoliday, 1'u8) # the first of those who play
      let led = memory.listLedTeams(orOnHoliday = true).mapIt(int(it))
      for number, club in led[0 .. 1] & 7:
        for place in 0 .. 1:
          computer.call(noteForm, {eax: club, edx: place, ebx: 10 * place - 3 * number})
      result = @[]
      for kind in -1 .. 1:
        for orOnHoliday in 0 .. 1:
          for exception in [-1, led[0], led[1]]:
            let count = computer.call(countLedTeams,
                                      {eax: kind, edx: exception, ebx: orOnHoliday})
            result.add Note(what: $(kind, orOnHoliday, exception), result: $count))
    pair.compareEverything
