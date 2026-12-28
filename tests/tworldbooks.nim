## The last day of a season for the books of a world, against the original.

import std/[options, os]
import host/[best_managers, computer, processor, stand_ins]
import io/award_layouts
import offices/[doors, own_books]
import original_saves/[addresses, award_reader, game_reader, original_memory]
import sim/[european_points, manager_tables, teams]
import sim/games except Player
import world/game_store
import states, suites, world_days
from player import newFolder
from walks import appoint, brentford, chelsea

const
  (closeBooks, showProgress) = (0x48690'u32, 0x184E4'u32)
  managerPoints = 0x1EFDCF'u32.listed
  managerSize = 0x27
  lateSeason = 20'u8 ## in which records are news, and the oldest seasons are forgotten
  seasonsBegun = 0xA44978'u32.listed
  pastAwards = 0xA3BCD4'u32.listed
  awardsKept = 14 ## of so many seasons
  season = 1997
  ratings = 0x81'u32 ## of a country, for each year

proc fillAwards(memory: OriginalMemory) =
  ## There were awards in each of the last seasons.
  for number in 0 ..< awardsKept:
    memory.write(pastAwards + uint32(number * annualAwardsSize + seasonPlace),
                 uint8(season - 1 - number - firstYear))

proc varyRatings(memory: OriginalMemory) =
  ## The countries of Europe were not equally good each year.
  for id, club in memory.readGame.clubs:
    if not club.isNational: continue
    for year in 0 ..< yearsCounted:
      memory.write(id.placeOf.address + ratings + uint32(4 * year), int32(1000 * year + int(id)))

proc earnFame(memory: OriginalMemory) =
  ## Whoever plays has earned a place in the hall of fame.
  let best = memory.readBestManagers
  memory.write(seasonsBegun, lateSeason)
  for number in 0 ..< memory.count(humanTable):
    var human: Human
    memory.refresh(HumanId(number), human)
    memory.write(managerPoints + uint32(int(human.manager) * managerSize),
                 int32(best[2 + 5 * number].points)) # as many as somebody has already

proc newDoors(store: GameStore): Doors =
  result = newDoors()
  result.enterHallOfFame = proc (people: seq[BestManager]) = store.enter(people)

proc compareBooks(path: string; prepare: proc (memory: OriginalMemory) = nil): int {.discardable.} =
  ## Close them, compare the hall of fame too, and return how many pages there were.
  let days = newWorldDays(path, prepare)
  days.hosted.standInFor(showProgress, proc (computer: Computer; registers: Registers): int32 = 0)
  let store = newGameStore(newFolder())
  store.bestManagers = days.hosted.memory.readBestManagers
  result = days.compareStep("the end of the books", closeBooks, proc () =
    days.world.closeBooks(days.display, store.newDoors))
  doAssert store.bestManagers == days.hosted.memory.readBestManagers
  days.close

suite "the last day of a season in a world":
  test "is that of the original when nobody plays":
    if findSeasonEnd().isNone: skip()
    else: compareBooks(findSeasonEnd().get)
  test "is that of the original when people play":
    check compareBooks(seasonFolder / "1998-06", proc (memory: OriginalMemory) =
      memory.appoint(chelsea, 0)
      memory.appoint(brentford, 1)
      memory.fillAwards
      memory.varyRatings
      memory.earnFame) > 0
