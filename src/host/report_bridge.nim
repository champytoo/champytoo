## The page about a match, and changing a team during it, in the place of the original's.

import ../io/texts
import ../mode/match_report
import ../sim/matches
import ../ui/display
import computer, guest_memory, live_match, original_backstage, photos, processor, stand_ins

const
  showReportAt = 0x20868'u32
  changeTeamAt = 0x6F940'u32
  choosePhotoAt = 0x79834'u32

proc showReports*(computer: Computer; display: Display) =
  ## Take over both.
  let backstage = computer.newBackstage
  computer.standInFor(showReportAt, proc (computer: Computer; registers: Registers): int32 =
    let title = computer.memory.readText(registers[eax]).decode
    let photo = computer.memory.keepPhoto
    computer.call(choosePhotoAt, {eax: int(computer.memory.readMatch.venue)})
    display.showReport(backstage, title)
    computer.memory.bringBack(photo))
  computer.standInFor(changeTeamAt, proc (computer: Computer; registers: Registers): int32 =
    display.changeTeam(backstage,
                       if (registers[edx] and 0xFF) == 0: homeSide else: awaySide))
