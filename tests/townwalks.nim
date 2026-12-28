## Clicking anything in games of the port alone, with the window closed now and then. Nothing may
## crash or lead nowhere, and nothing may be lost.
##
## `ROAM=20-40` in the environment takes these seeds, and more clicks for each.
##
## Needs nothing of the original.

import std/[options, os, strutils]
import invented_worlds, own_games, roaming, suites

const
  allLeagues = [@[0], @[1, 4, 8], @[2, 3, 5]]
  months = [(1997, 8), (1998, 7), (1997, 12), (1998, 6), (1998, 3)]
  fewClicks = 60
  manyClicks = 600
  usualSeeds = "2-3" # with three leagues, and with one

iterator seeds(): tuple[seed, clicks: int] =
  let chosen = getEnv("ROAM", usualSeeds).split('-')
  let clicks = if existsEnv("ROAM"): manyClicks else: fewClicks
  for seed in chosen[0].parseInt .. chosen[^1].parseInt: yield (seed, clicks)

proc tell(roamer: Roamer; seed: int) =
  ## Say how far somebody came. There is no game if they stopped at the first menu.
  if existsEnv("ROAM"): echo seed, ": ", roamer.world.game.today

suite "walks through a game of the port alone":
  test "lead to no crash and to no page without a way out in new games":
    for (seed, clicks) in seeds():
      let leagues = allLeagues[seed mod allLeagues.len]
      roam(seed, clicks, leagues, gameFolder = inventedFolder).tell(seed)

  test "do so neither with managers in the middle of talks nor later in the season":
    roam(1, fewClicks, [], newSharedWorld(), inventedFolder).tell(1)
    for (seed, clicks) in seeds():
      let (year, month) = months[seed mod months.len]
      let world = newWorldOn(Date(year: year, month: month, day: 1))
      roam(seed, clicks, [], world, inventedFolder).tell(seed)
