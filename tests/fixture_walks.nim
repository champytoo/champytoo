## Teams of a snapshot, and people who lead them.

import std/options
import host/live_game
import original_saves/[addresses, original_memory]
import sim/games

const
  arsenal* = "Arsenal"
  humanCountAt = 0xA4495A'u32.listed

func findTeam*(game: Game; name: string): ClubId =
  for id, club in game.clubs:
    if club.englishShortName == name: return id
  raise newException(KeyError, "there is no such team")

proc employ*(memory: OriginalMemory; clubs: varargs[string]) =
  ## Let people play as the managers of these clubs.
  let game = memory.readGame
  for i, club in clubs:
    let id = game.clubs[game.findTeam(club)].manager.get
    var manager = game.managers[id]
    manager.human = some(HumanId(i))
    memory.writeManager(id, manager)
    if i >= game.humans.len: # there were not so many before
      memory.writeHuman(HumanId(i), Human(manager: id))
      memory.write(humanCountAt, uint8(i + 1))
