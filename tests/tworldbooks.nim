## The last day of a season for the books of a world, against the original.

import std/[algorithm, options, os, sequtils]
import host/[best_managers, computer, processor, stand_ins]
import io/award_layouts
import play/doors
import play/days/closing_books
import original_saves/[addresses, award_reader, game_reader, original_memory]
import sim/[european_points, manager_tables, teams]
import sim/games except Player
import world/game_store
import states, suites, world_days
from player import newFolder
from walks import appoint, arsenal, brentford, chelsea

const
  (closeBooks, showProgress) = (0x48690'u32, 0x184E4'u32)
  managerPoints = 0x1EFDCF'u32.listed
  managerSize = 0x27
  lateSeason = 20'u8 ## in which records are news, and the oldest seasons are forgotten
  seasonsBegun = 0xA44978'u32.listed
  pastAwards = 0xA3BCD4'u32.listed
  awardsKept = 14 ## of so many seasons
  season = 1997
  enough = 2 ## people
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
  ## Two people have earned a place in the hall of fame. The last one to be looked at has as many
  ## points as the last one there by then, which is too few.
  let best = memory.readBestManagers
  memory.write(seasonsBegun, lateSeason)
  let people = sorted(toSeq(memory.readGame.humans.items).mapIt(int(it.manager)))
  for number, manager in people:
    let place = if number < enough: 2 + 5 * number else: best.high - enough
    memory.write(managerPoints + uint32(manager * managerSize), int32(best[place].points))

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
  test "rate a country by those of its clubs that played abroad":
    let atHome = EuropeanSeason()
    check rateCountry([atHome, EuropeanSeason(matches: 2, points: 3)]) == 3000
    check rateCountry([EuropeanSeason(matches: 9, points: 4), atHome,
                       EuropeanSeason(matches: 2, points: 3)]) == 3500
    check rateCountry([atHome]) == 0

  test "is that of the original when nobody plays":
    if findSeasonEnd().isNone: skip()
    else: compareBooks(findSeasonEnd().get)
  test "is that of the original when people play":
    check compareBooks(seasonFolder / "1998-06", proc (memory: OriginalMemory) =
      memory.appoint(chelsea, 0)
      memory.appoint(brentford, 1)
      memory.appoint(arsenal, 2)
      memory.fillAwards
      memory.varyRatings
      memory.earnFame) > 0
