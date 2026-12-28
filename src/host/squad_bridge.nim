## The page of a team, in the place of the original's.

import ../mode/[backstage, squad]
import ../original_saves/[guest_memory, layout, live_game]
import ../sim/games
import ../ui/display
import computer, new_players_bridge, original_backstage, processor, stand_ins

const
  showSquadAt* = 0x76154'u32
  openSquads = 0xA44964'u32.listed ## how many of these pages are open

proc countPage(memory: GuestMemory; step: int) =
  ## Note that one more page of a team is open, or one less.
  memory.write(openSquads, uint8(int(memory.read(openSquads, uint8)) + step))

proc showTeam(computer: Computer; display: Display; backstage: Backstage; team: ClubId;
              isPlaying: bool) =
  ## Show the page. A team that is not in a match now has a full squad meanwhile.
  computer.memory.countPage(1)
  if not isPlaying: computer.fillUpTeam(team, isForMatch = false)
  display.showSquad(backstage, team)
  if computer.memory.readClub(team).matchPhase == noMatch:
    computer.sendGuestsAway(team)
  computer.memory.countPage(-1)

proc showSquads*(computer: Computer; display: Display) =
  ## Take over the page of a team.
  let backstage = computer.newBackstage
  computer.standInFor(showSquadAt, proc (computer: Computer; registers: Registers): int32 =
    let team = ClubId(registers[eax] and 0xFFFF)
    let club = computer.memory.readClub(team)
    if club.continent == some(defunct):
      display.tell(Message(heading: club.englishLongName,
                           text: "No details are available since they no longer exist!"))
    else: computer.showTeam(display, backstage, team, isPlaying = club.matchPhase != noMatch))
