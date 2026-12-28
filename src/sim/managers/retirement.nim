## A person who plays stops being a manager.

import ../games

func retire*(game: var Game; manager: ManagerId) =
  ## Forget the person who plays as this manager. The last person gets the free number, so that the
  ## numbers stay without a gap.
  let (free, last) = (game.managers[manager].human.get, HumanId(game.humans.len - 1))
  game.humans[free] = game.humans[last]
  for other in game.managers.items.mitems:
    if other.human == some(last): other.human = some(free)
  game.managers[manager].human = none(HumanId)
  game.managers[manager].hasRetired = true
  game.humans.items.setLen(int(last))
