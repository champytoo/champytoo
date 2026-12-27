## The choice of a team, in the place of the original's.

import std/options
import ../mode/team_choice
import ../sim/[games, team_kinds]
import ../ui/display
import computer, guest_memory, live_game, processor, stand_ins

const
  chooseTeamAt* = 0x753A0'u32
  randomNumber = 0x1E3C8'u32
  wastedRange = 5
  clubsNumber = 0'u8
  nationalNumber = 1'u8
  noTeam = 0xFFFF'u32
  mostManagers = 400
  mostHumans = 16

func readRequest(memory: GuestMemory; registers: Registers; game: Game): TeamRequest =
  ## What the original asks for: `eax` is the address of the kind; `edx` which teams only; and `ebx`
  ## a team to leave out, or for a new manager his number.
  let number = registers[ebx] and 0xFFFF
  result.kind = TeamKind(memory.read(registers[eax], uint8))
  result.limit = case uint8(registers[edx] and 0xFF)
    of clubsNumber: onlyClubs
    of nationalNumber: onlyNational
    else: anyTeam
  if result.kind == vacantTeams:
    if game.managers.len < mostManagers and game.humans.len < mostHumans:
      result.newManager = some(int(number))
  elif number != noTeam: result.excluded = some(ClubId(number))

proc showTeamChoice*(computer: Computer; display: Display) =
  ## Take over the choice of a team.
  computer.standInFor(chooseTeamAt, proc (computer: Computer; registers: Registers): int32 =
    computer.call(randomNumber, {eax: wastedRange}) # or everything random would change after it
    let game = computer.memory.readGame
    let choice = display.chooseTeam(game, computer.memory.readRequest(registers, game))
    computer.memory.write(registers[eax], uint8(ord(choice.kind)))
    if choice.team.isSome: int32(choice.team.get) else: -1)
