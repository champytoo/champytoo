## Clubs that look for players, and talks about players, in a world and in the original.

import std/[options, os]
import random_deals, states, suites, world_days
import offices/[own_club_days, own_people, own_transfer_office]
import original_saves/[addresses, original_memory]
import world/worlds

const
  goShopping = 0x7BB28'u32
  goOnWithTalks = 0x7C590'u32
  daysPlayedAt = 0xA3AF7A'u32.listed
  mistakes = {low(YearMistake) .. high(YearMistake)}

proc countDay(days: WorldDays) =
  ## Another day has gone by since the game began.
  let count = days.world.game.daysPlayed + 1
  days.world.game.daysPlayed = count
  days.hosted.memory.write(daysPlayedAt, int16(count))

proc compareDeals(path: string; daysToSee: Slice[int]; seed: int;
                  vary: proc (memory: OriginalMemory)) =
  let days = newWorldDays(path, vary)
  let people = newPeople(days.world, days.display, mistakes)
  for day in daysToSee:
    let where = "seed " & $seed & ", day " & $day
    days.goTo(day)
    days.countDay
    days.compareStep(where & ", shopping", goShopping, seed = some(seed + day), own = proc () =
      people.tellDeadlines
      people.letClubsShop)
    days.compareStep(where & ", talks", goOnWithTalks, seed = some(seed + day), own = proc () =
      people.letTalksGoOn)
  days.close

suite "the talks of a world":
  test "are those of the original when nobody plays":
    compareDeals(stateFolder / "seasons" / "france-italy-spain" / "1997-08", 4 .. 8, 0, nil)
  test "are those of the original with all kinds of deals":
    # Not with every seed: a player's page that is opened on the way shows the game of the screen,
    # which knows nothing of new deals.
    for seed in 0 .. 2: compareDeals(mainMenu.makePath, 21 .. 23, seed, openMarket(seed, 25))
  test "are those of the original when a club has spent its money":
    compareDeals(mainMenu.makePath, 21 .. 21, 0, spendMoney)
