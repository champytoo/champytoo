## What competitions do every day, one after the other, in the place of the original's routine that
## calls them.

import std/options
import ../original_saves/layout
import ../sim/[competition_days, football_year, games]
import computer, live_calendar, processor, stand_ins

type Routine = tuple[start, returnsTo: Address]

const
  begunAt = 0x31EE1'u32
  overAt = 0x320CC'u32
  showProgressAt = 0x184E4'u32
  progressBefore = [championsLeague, faCup] ## Between these groups the bar of a new season grows.
  competitionRoutines*: seq[Routine] = @[
    (0x95E2C'u32, 0x31EE6'u32), (0x958E8, 0x31EEB), (0x94294, 0x31EF0), (0x98140, 0x31EF5),
    (0x973E0, 0x31EFA), (0x98D34, 0x31EFF),
    (0x99BEC, 0x31F27), (0x9C01C, 0x31F2C), (0x9D94C, 0x31F31), (0x9EA68, 0x31F36),
    (0x9EE6C, 0x31F3B),
    (0x9F71C, 0x31F6C), (0xA04CC, 0x31F71), (0xA14A0, 0x31F76), (0xA23FC, 0x31F7B),
    (0xA3188, 0x31F80), (0xA3CFC, 0x31F85), (0xA4970, 0x31F8A), (0xA55E0, 0x31F8F),
    (0xA2680, 0x31F94),
    (0xA5E84, 0x31FA2), (0xA6824, 0x31FA7), (0xA71D0, 0x31FAC), (0xA7ED0, 0x31FB1),
    (0xA8654, 0x31FB6), (0xA8E90, 0x31FBB), (0xA9664, 0x31FC0), (0xA76EC, 0x31FC5),
    (0xAA61C, 0x31FD3), (0xA9D34, 0x31FD8), (0xAB1A0, 0x31FDD), (0xABC18, 0x31FE2),
    (0xAFDF4, 0x31FF0), (0xB0664, 0x31FF5), (0xB1168, 0x31FFA), (0xB1B88, 0x31FFF),
    (0xAC854, 0x3200D), (0xADD6C, 0x32012), (0xAED70, 0x32017), (0xAF7CC, 0x3201C),
    (0xAD0D4, 0x32021), (0xAD450, 0x32026),
    (0xB2BF0, 0x32034), (0xB25A0, 0x32039), (0xB379C, 0x3203E), (0xB412C, 0x32043),
    (0xB4E60, 0x32051), (0xB57E8, 0x32056), (0xB5EC0, 0x3205B), (0xB66C4, 0x32060),
    (0xB6CB4, 0x32065),
    (0xB78F0, 0x32073), (0xB8038, 0x32078), (0xB86B4, 0x3207D), (0xB9110, 0x32082),
    (0xB9790, 0x32087),
    (0xBA9DC, 0x32095), (0xBA33C, 0x3209A), (0xBB590, 0x3209F), (0xBBE04, 0x320A4),
    (0xBC3D4, 0x320A9)] ## in the order of `dailyOrder`

static: doAssert competitionRoutines.len == dailyOrder.len

proc goOnWith(computer: Computer; first: int) =
  ## Begin with the first competition from this one on that is played. Each comes back here.
  let day = computer.memory.readYearDay
  template showProgress() =
    if day.today.isYearStart: computer.call(showProgressAt, {eax: 0, edx: 0})
  for number in first ..< competitionRoutines.len:
    let (competition, country) = (dailyOrder[number].competition,
                                  dailyOrder[number].country)
    if competition in progressBefore: showProgress()
    if country.isNone or country.get in day.leagues:
      let routine = competitionRoutines[number]
      computer.beginRoutine(routine.start, noRegisters, routine.returnsTo)
      return
  showProgress()
  computer.processor[eip] = overAt.listed

proc runCompetitions*(computer: Computer) =
  ## Take over from now on.
  computer.takeOverAt(begunAt, proc () = computer.goOnWith(0))
  proc continueAfter(number: int) =
    computer.takeOverAt(competitionRoutines[number].returnsTo, proc () =
      computer.goOnWith(number + 1))
  for number in 0 ..< competitionRoutines.len: continueAfter(number)
