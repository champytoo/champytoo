## The first matches of a team that a person leads in a game of the port alone. From the same world
## a match has to go the same way again, whatever the program has done before.
##
## Needs nothing of the original.

import std/options
import ui/[letters, menus, page_parts]
import invented_files, own_games, own_leaders, repeated_matches, suites
from folders import newFolder

const
  (englishLeague, someClub) = (0, 1) ## places in lists
  creation = [startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yesTarget,
              doneTarget]
  names = ["", "Ada", "Lovelace"]

func hasPlayedTwice(world: World): bool =
  let team = world.findLed
  team.isSome and world.ownMatches(team.get) == 2

suite "matches of the port alone":
  test "go the same way again from the same world":
    let before = World()
    let first = newFolder().playFirst(names, creation, before, hasPlayedTwice,
                                      gameFolder = inventedFolder)
    first.compare(before.playAgain(hasPlayedTwice, gameFolder = inventedFolder), before)
