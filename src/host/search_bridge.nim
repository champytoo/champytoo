## The search for players and the shortlist, in the place of the original's.

import ../mode/search
import ../original_saves/[guest_memory, layout]
import ../sim/lists
import ../ui/display
import computer, live_market, live_scouting, processor, stand_ins

const
  showSearchAt* = 0x903C0'u32 ## of the team in `eax`; with 1 in `edx`, its shortlist
  currentTeam = 0xA3AF76'u32.listed
  noTeam = -1'i16

proc showSearches*(live: LiveMarket; display: Display; keepsWrongAges: bool) =
  ## Take over the search for players.
  live.computer.standInFor(showSearchAt, proc (computer: Computer; registers: Registers): int32 =
    let team = ClubId(registers[eax] and 0xFFFF)
    computer.memory.write(currentTeam, int16(team))
    display.searchPlayers(live.newScouting(team),
                          isShortlist = (registers[edx] and 0xFF) != 0, keepsWrongAges)
    computer.memory.write(currentTeam, noTeam))
