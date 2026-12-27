## The list of names for a new player, in the place of the original's.

import ../sim/[games, new_names, random]
import computer, guest_memory, layout, live_game, live_names, processor, stand_ins

const
  listNamesAt = 0x66AB4'u32
  readClockAt = 0x1E368'u32
  restartRandomAt = 0x1E358'u32
  whimAt = 0x585819'u32.listed
  clubSize = 0x5BA

proc restartRandom*(computer: Computer) =
  ## Let everything random after this depend on the time of day, as the original does.
  computer.call(restartRandomAt, {eax: int(computer.call(readClockAt, noRegisters))})

func readWhim(memory: GuestMemory; club: int): int =
  int(memory.read(whimAt + uint32(club * clubSize), uint8))

func beginNames*(start: int; kind: NameKind; whim: int): Random =
  ## The generator that decides where the list begins, which is the same each time.
  const whimWorth = 256
  Random(state: cast[uint32](int32(start + ord(kind) + whim * whimWorth)))

proc listNewNames*(computer: Computer) =
  ## Take over the list from now on. The original wants the names from country `edx`, of the kind
  ## `ebx`, at the address `ecx`, and how many there are at the address on the stack. What `eax`,
  ## the kind and the country are decides where the list begins, so it is the same each time.
  computer.standInFor(listNamesAt, stackArguments = 1,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    let memory = computer.memory
    let nation = registers.readShort(edx)
    let kind = int(registers[ebx] and 0xFF)
    var random = beginNames(registers.readShort(eax), NameKind(kind), memory.readWhim(nation))
    let list = listNames(memory.readNames, memory.readHomes, ClubId(nation), NameKind(kind), random)
    for i, number in list: memory.write(registers[ecx] + uint32(4 * i), uint32(number))
    memory.write(memory.read(registers[esp] + 4, Address), uint32(list.len))
    computer.restartRandom)
