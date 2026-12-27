## A person joins the game as the manager of a team, or leaves one.
##
## What that does to the records of the team, and to a player who was its manager, is still the
## original's.

import std/options
import ../io/texts
import ../sim/[career_notes, games]
import boards_bridge, computer, guest_memory, layout, live_game, manager_careers, processor

const
  addName = 0x1B704'u32 ## of one kind to all names, and return where the text is
  anyNation = -1
  teamRecords = 0x2DE5C'u32
  releasePlayer = 0x88528'u32
  toNoClub = 0xA3AF48'u32.listed ## the club that a player without one is at

type NameKind = enum
  firstNames = 3, secondNames = 4

proc store(computer: Computer; name: string; kind: NameKind): Address =
  ## Add a name to those that the original knows.
  computer.memory.writeBytes(textPlace, name.encode & "\0")
  cast[Address](computer.call(addName, {eax: int(textPlace), edx: ord(kind), ebx: anyNation}))

proc join*(computer: Computer; game: Game; team: ClubId; manager: Manager) =
  ## Let a new person lead a team.
  let id = ManagerId(game.managers.len)
  let names = [computer.store(manager.firstName, firstNames),
               computer.store(manager.secondName, secondNames)]
  computer.memory.storeNewManager(id, manager, names)
  if not game.isBeingSetUp: computer.call(teamRecords, {eax: int(team)})
  let before = game.clubs[team].manager
  if before.isSome and game.managers[before.get].player.isSome:
    computer.call(releasePlayer, {eax: int(game.managers[before.get].player.get),
                                  edx: int(computer.memory.read(toNoClub, int16))})
  let boards = computer.newBoards
  if before.isSome: boards.dismiss(team)
  boards.engage(team, id)
  computer.noteStart(team)
  computer.memory.countNewManager

proc leave*(computer: Computer; team: ClubId) =
  ## The manager of a team has given up the job.
  computer.noteEnd(team, resigned)
  computer.newBoards.dismiss(team)
