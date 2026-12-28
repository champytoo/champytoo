## A game that the original has saved, made into one of the port's. Nothing of the original runs for
## it.

import std/options
from ../sim/managers/boards import mendTrials
import ../world/[guests, landmarks, worlds]
import original_memory, sentences, stored_games, world_reader

proc importGame*(read: FileReader; commentary: string; random: Random;
                 mixesUpClubs = false; keepsWrongYears = false): World =
  ## `commentary` is the file with the sentences for the matches, which the original keeps among the
  ## names. A saved game does not have the state of the random numbers: it goes on with these.
  ## The last two are for a comparison with the original.
  let memory = newOriginalMemory()
  memory.restore(read)
  memory.loadCommentary(commentary)
  var histories: Histories
  for file, contents in histories.mpairs: contents = read($file)
  result = memory.readWorld(histories)
  result.random = random
  result.game.mendTrials
  result.game.findTeams(result.names, mixesUpClubs)
  if not keepsWrongYears:
    for annals in result.playerAnnals.items.mitems: annals.career.correctYears(result.game.season)
  result.game.offeredClub = none(ClubId)
  result.lastSave = result.game.today
  result.forgetGuests # they are gone when the game is saved, but not their numbers
