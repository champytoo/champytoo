## Small things about clubs that routines of the original still ask for, or have noted.

import ../original_saves/live_game
import ../sim/[games, recent_form, teams]
import computer, led_teams, processor, stand_ins

const
  noteFormAt = 0x7A020'u32
  countLedTeamsAt = 0x7A258'u32
  anything = -1

func readByte(registers: Registers; register: Register): int =
  int(cast[int8](registers[register] and 0xFF))

proc noteForm(computer: Computer; registers: Registers): int32 =
  ## `eax` is the club, `edx` is 0 for a match at home, and `ebx` has what it was worth.
  let (memory, id) = (computer.memory, ClubId(registers.readShort(eax)))
  var club: Club
  memory.refresh(id, club)
  club.noteForm(isAtHome = registers.readByte(edx) == 0, registers.readByte(ebx))
  memory.writeClub(id, club)

proc countLedTeams(computer: Computer; registers: Registers): int32 =
  ## `eax` tells whether to count national teams or clubs, or both. The one in `edx` does not count,
  ## and those of people on holiday only if `ebx` says so.
  let (wanted, exception) = (registers.readByte(eax), ClubId(registers.readShort(edx)))
  var club: Club
  for team in computer.memory.listLedTeams(orOnHoliday = registers.readByte(ebx) != 0):
    computer.memory.refresh(team, club)
    if team != exception and wanted in [anything, ord(club.isNational)]: inc result

proc answerAboutClubs*(computer: Computer) =
  ## Take over from now on.
  computer.standInFor(noteFormAt, noteForm)
  computer.standInFor(countLedTeamsAt, countLedTeams)
