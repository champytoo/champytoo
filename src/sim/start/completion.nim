## All that the database does not know of a player, made up when a game begins, or when he comes to
## replace somebody who has retired.

import ../[bugs, games, random, teams]
import missing_attributes, missing_facts, missing_talent, profiles

func complete*(game: Game; id: PlayerId; others: Others; kept: set[Bug];
               random: var Random): Player =
  ## The player with everything known.
  result = game.players[id]
  let today = game.today.get
  result.completeBirth(today, others, random)
  result.completePositions(game.isBritish(result.nation.get), random)
  result.completeSides(random)
  result.fitPlacesTogether
  var origin = game.findOrigin(result, random)
  result.completeTalent(result.age(today), origin, random)
  result.completeNerves(result.age(today), origin, random)
  result.hasWorkPermit = true
  result.completeAttributes(id, others, isNewGame = game.isBeingSetUp, kept, random)
