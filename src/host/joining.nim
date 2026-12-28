## A person joins the game as the manager of a team, or leaves one.

import std/options
import ../io/texts
import ../original_saves/[guest_memory, layout, live_game]
import ../sim/[career_notes, games]
import boards_bridge, club_records_bridge, computer, live_moves, manager_careers, processor

const
  addName = 0x1B704'u32 ## of one kind to all names, and return where the text is
  anyNation = -1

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
  if not game.isBeingSetUp: computer.noteBest(team)
  let before = game.clubs[team].manager
  if before.isSome and game.managers[before.get].player.isSome:
    computer.followMarket.release(game.managers[before.get].player.get)
  let boards = computer.newBoards
  if before.isSome: boards.dismiss(team)
  boards.engage(team, id)
  computer.noteStart(team)
  computer.memory.countNewManager

proc leave*(computer: Computer; team: ClubId) =
  ## The manager of a team has given up the job.
  computer.noteEnd(team, resigned)
  computer.newBoards.dismiss(team)
