## A game that the original has saved, made into one of the port's. Nothing of the original runs for
## it.

import std/options
import ../sim/squads
import ../world/[landmarks, worlds]
import guest_memory, live_world, sentences, stored_games

func forgetGuests(world: World) =
  ## A player who was made up for a match is gone when the game is saved, but the number that he had
  ## can still be in the squad that he was in or behind it. In the reports of his matches it leads
  ## to nobody already, as they compare the names.
  template forget(player: var Option[PlayerId]) =
    if player.isSome and int(player.get) >= world.game.players.len: player = none(PlayerId)
  for id in world.game.clubs.ids:
    discard world.game.sendGuestsAway(id, world.game.players.len)
    for member in world.game.clubs[id].squad.mitems: member.forget
    for shirt in world.game.clubs[id].shirts.mitems: shirt.wearer.forget

proc importGame*(read: FileReader; commentary: string; random: Random;
                 mixesUpClubs = false): World =
  ## `commentary` is the file with the sentences for the matches, which the original keeps among the
  ## names. A saved game does not have the state of the random numbers: it goes on with these.
  let memory = newGuestMemory()
  memory.restore(read)
  memory.loadCommentary(commentary)
  var histories: Histories
  for file, contents in histories.mpairs: contents = read($file)
  result = memory.readWorld(histories)
  result.random = random
  result.game.findTeams(result.names, mixesUpClubs)
  result.game.offeredClub = none(ClubId)
  result.lastSave = result.game.today
  result.forgetGuests
