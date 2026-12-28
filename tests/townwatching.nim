## Matches of others that somebody watches in the middle of a season, in a game of the port alone.

import std/[os, sequtils]
import own_games, repeated_matches, states, suites, walks
from player import computer, newFolder

const seenMatches = 4

func countSeen(world: World): int = world.reports.countIt(it.match.showing == wholeMatch)

func hasSeen(world: World): bool = world.countSeen >= seenMatches

suite "watched matches of the port alone":
  test "go the same way again from the same world":
    let (player, before, folder) = (restoreFrom(seasonFolder / "1997-12"), World(), newFolder())
    player.computer.memory.appoint(arsenal, 0)
    folder.putGame(player.readWorld, slot)
    let first = folder.playFirst([], restoring, before, hasSeen, isWatching = true)
    first.compare(before.playAgain(hasSeen, isWatching = true), before)
