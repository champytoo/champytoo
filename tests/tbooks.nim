## The last day of a season for the books, and small questions about clubs, against the original.

import std/[sequtils, sets]
import original_saves/[addresses, game_reader, original_memory]
import sim/european_points
import sim/games except Player
import host/[best_managers, computer, disk, led_teams, processor]
import match_days, pairs, player, states, suites

const
  hallFile = "hiscores.bin"
  hallOfFame = (start: 0x1CF4E8'u32.listed, size: 0x1338)
  closeBooks = 0x48690'u32
  careersCount = 0xA3AF32'u32.listed
  fewCareers = 40'i16 ## the others are closed in the same way, but slowly in the original
  managerPoints = 0x1EFDCF'u32.listed
  managerSize = 0x27
  isOnHoliday = 0x18CDC2'u32.listed
  noteForm = 0x7A020'u32
  countLedTeams = 0x7A258'u32

proc compareFiles(pair: Pair) =
  ## Everybody and every club has a place in a file for the past.
  let (one, other) = (pair.original.computer.disk, pair.port.computer.disk)
  check one.writtenFiles.toHashSet == other.writtenFiles.toHashSet
  for name in one.writtenFiles:
    if name != hallFile and one.readWritten(name) != other.readWritten(name):
      checkpoint name
      fail()

proc compareHall(pair: Pair) =
  ## The original leaves the ends of longer names behind shorter ones, also in the file.
  let memory = pair.port.computer.memory
  check pair.port.computer.disk.readWritten(hallFile) ==
    memory.readBytes(hallOfFame.start, hallOfFame.size)
  let (one, other) = (pair.original.computer.memory, pair.port.computer.memory)
  check one.readBestManagers == other.readBestManagers
  for memory in [one, other]: memory.writeBestManagers(one.readBestManagers)

proc fewBooks(memory: OriginalMemory) =
  ## Not all careers, and whoever plays has earned a place in the hall of fame.
  memory.write(careersCount, fewCareers)
  let best = memory.readBestManagers
  for number in 0 ..< memory.count(humanTable):
    var human: Human
    memory.refresh(HumanId(number), human)
    memory.write(managerPoints + uint32(int(human.manager) * managerSize),
                 int32(best[2 + 5 * number].points)) # as many as somebody has already

suite "the books of a season":
  test "are closed as in the original":
    var pair = newPair(severalManagers, fewBooks)
    pair.ignoresAnswers = true
    pair.clearUnknowns
    pair.begin(closeBooks, {eax: 0}, "the end of the books")
    pair.compareFiles
    pair.compareHall
    pair.compareEverything(awardScratch)

  test "rate a country by those of its clubs that played abroad":
    let atHome = EuropeanSeason()
    check rateCountry([atHome, EuropeanSeason(matches: 2, points: 3)]) == 3000
    check rateCountry([EuropeanSeason(matches: 9, points: 4), atHome,
                       EuropeanSeason(matches: 2, points: 3)]) == 3500
    check rateCountry([atHome]) == 0

  test "leave the same small answers about clubs":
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
