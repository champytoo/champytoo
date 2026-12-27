## A game that the original has saved, made into one of the port's. Nothing of the original runs for
## it.

import std/options
import ../world/[landmarks, worlds]
import guest_memory, live_world, sentences, stored_games

func forgetGuests(world: World) =
  ## A player who was made up for a match is gone when the game is saved, but the number that he had
  ## is still with the reports of his matches. It is nobody's now.
  func isGone(player: Option[PlayerId]): bool =
    player.isSome and int(player.get) >= world.game.players.len
  for report in world.reports.mitems:
    for names in report.names.mitems:
      for name in names.mitems:
        if name.player.isGone: name.player = none(PlayerId)
  for club in world.game.clubs.items.mitems:
    for shirt in club.shirts.mitems:
      if shirt.wearer.isGone: shirt.wearer = none(PlayerId)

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
