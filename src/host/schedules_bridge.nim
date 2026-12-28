## The schedules of leagues and groups, in the place of the original's.

import ../original_saves/[guest_memory, layout]
import ../sim/[matches, neighbors_apart, round_robin]
import computer, partial_game, processor, stand_ins, table_places

const
  beginAt* = 0x44658'u32
  nextMatchAt* = 0x4480C'u32
  keepApartAt* = 0x448A8'u32

  # How far somebody is in a schedule stays in the original's memory, as its routines go on after a
  # snapshot. The matches it would write down before it begins are not needed.
  returnAt = 0xA44952'u32.listed ## and then the round and the team
  teamCountAt = 0xA44959'u32.listed
  placeCountAt = 0xA4495B'u32.listed

proc writeTurn(memory: GuestMemory; turn: Turn) =
  for i, number in [ord(turn.isReturn), turn.round, turn.team]:
    memory.write(returnAt + uint32(i), uint8(number))

func readTurn(memory: GuestMemory): Turn =
  Turn(isReturn: memory.read(returnAt, uint8) != 0, round: int(memory.read(returnAt + 1, uint8)),
       team: int(memory.read(returnAt + 2, uint8)))

proc makeSchedules*(computer: Computer) =
  ## Take over from now on.
  let partial = computer.memory.newPartialGame
  computer.standInFor(beginAt, proc (computer: Computer; registers: Registers): int32 =
    let teams = int(registers[eax] and 0xFF)
    computer.memory.write(teamCountAt, uint8(teams))
    computer.memory.write(placeCountAt, uint8(teams.countPlaces))
    computer.memory.writeTurn(Turn()))
  computer.standInFor(nextMatchAt, proc (computer: Computer; registers: Registers): int32 =
    let memory = computer.memory
    var turn = memory.readTurn
    let teams = turn.findNextMatch(int(memory.read(teamCountAt, uint8)))
    memory.writeTurn(turn)
    memory.write(registers[eax], uint8(teams[homeSide]))
    memory.write(registers[edx], uint8(teams[awaySide])))
  computer.standInFor(keepApartAt, proc (computer: Computer; registers: Registers): int32 =
    let table = int(registers[edx] and 0xFF)
    let teams = computer.memory.readTeams(table)
    for team in teams: partial.refreshGround(team)
    computer.memory.writeTeams(table, partial.game.keepNeighborsApart(teams)))
