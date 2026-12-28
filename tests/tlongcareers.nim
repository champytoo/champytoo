## Careers that last for longer than the original has room for.
##
## Needs nothing of the original.

import std/options
import sim/games
import sim/players/careers
import world/[saved_games, worlds]
import suites

suite "long careers":
  test "keep all seasons, however many they are, and in a saved game too":
    const years = 1998 .. 2060
    var player = Player(club: some(ClubId(0)))
    var career: Career
    for year in years:
      player.domesticSeason.games = year mod 40
      career.noteSeason(player, year)
    check career.len == years.len
    check (career[0].year, career[^1].year) == (years.b, years.a)
    let world = World()
    world.playerAnnals.add PlayerAnnals(career: career)
    check readSavedGame(world.toSavedGame("long")).playerAnnals[PlayerId(0)].career == career
