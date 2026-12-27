## Who comes for a manager that has retired, in the place of the original's routine.

import ../sim/[market, successors]
import careers_bridge, computer, fixes, guest_memory, layout, live_game, live_people, naming,
    processor, stand_ins

const
  replaceManagerAt* = 0x4BE1C'u32
  saveCareerAt = 0x3C880'u32 ## of a manager
  (careerAt, careerSize) = (0x9FAD40'u32.listed, 0xA9EC) ## of the one whom it is about now
  unknown23At = 0x23'u32 ## of a manager

proc clearCareer(people: LivePeople; id: ManagerId) =
  ## Nothing is known of somebody new.
  let memory = people.memory
  memory.write(id.placeOf.address + unknown23At, 0'u32)
  zeroMem(memory.place(careerAt, careerSize), careerSize)
  people.computer.call(saveCareerAt, {eax: memory.readSlot, edx: int(id)})

proc begin(people: LivePeople; id: ManagerId; player: PlayerId; hasOwnSkills: bool) =
  ## Let a player become a manager, who keeps his name. The original takes his skills from the
  ## record behind that of the last player, where mostly nobody is.
  let memory = people.memory
  let career = people.computer.readCareer(player)
  const nameSize = 8
  copyMem(memory.place(id.placeOf.address, nameSize),
          memory.place(player.placeOf.address, nameSize), nameSize)
  let skilled = if hasOwnSkills: people.market.player(player)
                else: memory.readPlayer(PlayerId(memory.countPlayers))
  people.market.game.takeOver(id, player, career, skilled, people.random)
  people.store(player)

proc replaceManagers*(computer: Computer; kept: set[Bug]) =
  ## Take over from now on. `eax` is the manager.
  let people = computer.newLivePeople
  computer.standInFor(replaceManagerAt, proc (computer: Computer; registers: Registers): int32 =
    let id = ManagerId(registers.readShort(eax))
    people.refresh
    template manager: untyped = people.market.game.managers[id]
    let (nation, player) = (manager.nation.get, manager.player)
    people.giveName(computer.memory.readNameTable, nation, id.placeOf.address)
    people.market.game.begin(id, people.random)
    if player.isSome: people.store(player.get)
    people.clearCareer(id)
    let former = people.market.game.findFormerPlayer(nation, computer.memory.countPlayers,
                                                     people.random)
    if former.isSome:
      people.begin(id, former.get, hasOwnSkills = strangersSkills notin kept)
    people.store(id)
    people.storeRandom)
