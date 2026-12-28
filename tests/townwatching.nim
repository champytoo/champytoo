## Matches of others that somebody watches in the middle of a season, in a game of the port alone.
##
## Needs nothing of the original.

import std/sequtils
import invented_worlds, own_games, repeated_matches, suites
from folders import newFolder

const
  seenMatches = 4
  october = Date(year: 1997, month: 10, day: 1)

func countSeen(world: World): int = world.reports.countIt(it.match.showing == wholeMatch)

func hasSeen(world: World): bool = world.countSeen >= seenMatches

suite "watched matches of the port alone":
  test "go the same way again from the same world":
    let (world, before, folder) = (newWorldOn(october), World(), newFolder())
    world.letJoin(world.clubsOf(englishPremier)[0])
    folder.putGame(world, slot, inventedFolder)
    let first = folder.playFirst([], restoring, before, hasSeen, isWatching = true, inventedFolder)
    first.compare(before.playAgain(hasSeen, isWatching = true, inventedFolder), before)
