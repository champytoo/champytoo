## A person joins the game as the manager of a team, or leaves one.
##
## The port knows who they are. What that does to the team, to the manager who has to leave it and
## to the history of both is still the original's.

import std/options
import ../io/texts
import ../sim/[games, teams]
import computer, fraction_calls, guest_memory, layout, live_game, processor

const
  addName = 0x1B704'u32 ## of one kind to all names, and return where the text is
  anyNation = -1
  teamRecords = 0x2DE5C'u32
  releasePlayer = 0x88528'u32
  toNoClub = 0xA3AF48'u32.listed ## the club that a player without one is at
  releaseManager = 0x52F30'u32
  engage = 0x52CB8'u32
  noteInCareer = 0x4EEC8'u32
  (tookOver, resigned) = (0, 1) ## what is noted
  noDivision = -1

type NameKind = enum
  firstNames = 3, secondNames = 4

proc store(computer: Computer; name: string; kind: NameKind): Address =
  ## Add a name to those that the original knows.
  computer.memory.writeBytes(textPlace, name.encode & "\0")
  cast[Address](computer.call(addName, {eax: int(textPlace), edx: ord(kind), ebx: anyNation}))

proc noteStart(computer: Computer; game: Game; team: ClubId) =
  ## Begin the career of the new manager.
  let division = if game.isNational(team): noDivision
                 elif game.clubs[team].division.isSome: int(game.clubs[team].division.get)
                 else: noDivision
  let (club, league) = (halves(float64(int(team))), halves(float64(division)))
  computer.call(noteInCareer, noRegisters, int(team), tookOver, club[0], club[1], league[0],
                league[1])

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
  computer.call(releaseManager, {eax: int(team)})
  computer.call(engage, {eax: int(team), edx: int(id)})
  computer.noteStart(game, team)
  computer.memory.countNewManager

proc leave*(computer: Computer; team: ClubId) =
  ## The manager of a team has given up the job.
  let number = halves(float64(int(team)))
  computer.call(noteInCareer, noRegisters, int(team), resigned, number[0], number[1])
  computer.call(releaseManager, {eax: int(team)})
