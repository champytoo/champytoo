## How a season begins in a world, against the hosted game: what everybody has then, and what all
## competitions plan on its first day.

import std/os
import host/[computer, fixes, guest_memory, layout, live_game, live_random, season_start_bridge]
import mode/[football_year, game_shelf]
import offices/[own_people, own_year_office]
import competition_offices, countries, cup_days, new_games, pairs, states, suites, world_days
import world/creation
from player import close, computer, gameFolder, newFolder

const
  competitionsAt = 0x31EE0'u32
  pointsAt = [0x1F'u32, 0x23]
  cancelledAt = 0xD9'u32 ## in a club
  closeSeasonAt = 0xA44971'u32.listed
  seasonsBegunAt = 0xA44978'u32.listed
  firstDay = Date(year: 1998, month: 7, day: 16)
  newLeagues = [{england, italy, spain}, {netherlands, belgium, portugal}]

proc giveTraces(memory: GuestMemory) =
  ## Let each manager have points of both kinds, and all clubs have cancelled a friendly match.
  for number in 0 ..< memory.countManagers:
    for start in pointsAt:
      memory.write(ManagerId(number).placeOf.address + start, int32(number + 9))
  for id in memory.readGame.clubs.ids: memory.write(id.placeOf.address + cancelledAt, 1'u8)
  memory.write(closeSeasonAt, 1'u8)

proc beginSeason(days: WorldDays; where: string; hasEnded: bool) =
  ## Compare the steps that only the first day of a season has, or that have most to do then.
  let doors = days.world.newPrizeDoors(days.screen)
  let office = newPeople(days.world, days.display).newYearOffice(doors)
  days.compareStep(where & ", everybody", startSeasonAt,
                   proc () = office.perform(newSeasonBegins))
  if hasEnded: # else clubs still know how far they came in the last one
    days.compareStep(where & ", competitions", competitionsAt,
                     proc () = office.perform(competitionsGoOn))

suite "a season of a world":
  test "begins as in the hosted game":
    for (path, seasons) in {mainMenu.makePath: 1, mainMenu.makePath: 2,
                            seasonFolder / "1998-05": 2}:
      let begun = seasons
      let days = newWorldDays(path, proc (memory: GuestMemory) =
        memory.giveTraces
        if begun == 1: memory.leadCountry
        memory.write(seasonsBegunAt, uint8(begun))
        memory.setToday(firstDay))
      days.beginSeason(path & " for the time " & $seasons, hasEnded = false)
      days.close

  test "begins after another one, with what the competitions plan":
    for (leagues, day) in {{france, italy, spain}: "1998-07-16",
                           {england, scotland, germany}: "1999-07-16"}:
      let path = leagues.seasonsFolder / day
      if not fileExists(path): continue
      let days = newWorldDays(path)
      days.beginSeason(path, hasEnded = true)
      days.close

  test "begins in a game that was created without the original":
    for leagues in newLeagues:
      let pair = newStartingPair()
      let random = pair.port.computer.memory.readRandom
      check pair.findDifferenceInLoading(leagues, last = loadCommentary) == ""
      pair.port.begin(pageBugs)
      let path = newFolder() / "begun"
      pair.port.save(path)
      let days = newWorldDays(path, created = create(NewWorld(
        leagues: leagues, random: random, mistakes: allMistakes,
        readOfficial: openOfficial(gameFolder))))
      days.beginSeason("the first season of " & $leagues, hasEnded = true)
      days.close
      pair.close
