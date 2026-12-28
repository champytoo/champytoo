## Who gets the awards in a world, against the original.

import std/[options, os]
import states, suites, world_days
import host/[awards_bridge, live_game, market_bridge, processor]
import mode/football_year
import offices/[own_awards, own_people, own_year_office]
import original_saves/original_memory
import world/season_records
from walks import appoint, brentford, chelsea

const
  spring = "1998-05"
  oldMistakes = {foulPlayAward, rareEuropeanMatches}

proc praise(memory: OriginalMemory) =
  ## Let two people play who have done better than all other managers.
  memory.appoint(chelsea, 0)
  memory.appoint(brentford, 1)
  let game = memory.readGame
  for human in game.humans.items:
    var manager = game.managers[human.manager]
    (manager.points, manager.monthPoints) = (1_000_000, 100_000)
    memory.writeManager(human.manager, manager)

proc compareAwards(path: string; prepare: proc (memory: OriginalMemory) = nil): int =
  ## Give and show all of them, twice for the year. Returns how many pages there were.
  let days = newWorldDays(path, prepare)
  let office = newPeople(days.world, days.display, oldMistakes).newYearOffice
  result = 0
  for (step, listing) in {awardsOfMonthAreGiven: giveMonthlyAwardsAt,
                          awardsOfMonthAreShown: monthlyAwardsAt,
                          awardsOfYearAreGiven: giveAnnualAwardsAt,
                          awardsOfYearAreShown: annualAwardsAt,
                          awardsOfYearAreGiven: giveAnnualAwardsAt}:
    let step = step
    result += days.compareStep($step, listing, proc () = office.perform(step))
  days.close

func findScorer(world: World; division: CompetitionId): PlayerId =
  ## Who has the most goals in a division.
  result = PlayerId(0)
  var most = -1
  for (id, record) in world.readSeasons(division):
    if record.goals <= most: continue
    most = record.goals
    result = id

proc compareFreeScorer() =
  ## Let the club of the best scorer release him before he gets his award.
  let days = newWorldDays(seasonFolder / spring)
  let people = newPeople(days.world, days.display, oldMistakes)
  template game: untyped = days.world.game
  let scorer = days.world.findScorer(game.leagues[england].divisions[0])
  days.vary(proc (memory: OriginalMemory) = discard) # looking for him has counted seasons
  let (club, freeTransfer) = (game.players[scorer].club.get, game.freeTransfer.get)
  days.compareStep("the release", releaseAt, registers = @[(eax, int(scorer)),
                                                           (edx, int(freeTransfer))],
                   own = proc () =
    people.onNewMarket: people.market.release(scorer, freeTransfer, people.books))
  days.compareStep("the awards", giveAnnualAwardsAt, proc () = people.giveAnnualAwards)
  let award = days.world.trophies.seasons[0].countries[england].divisions[0].topScorer
  check award.secondName == game.players[scorer].secondName
  check award.club == club
  days.close

suite "the awards of a world":
  test "are those of the original when nobody plays":
    check compareAwards(seasonFolder / spring) > 0
  test "are those of the original when people win some":
    check compareAwards(seasonFolder / spring, praise) > 6
  test "name the last club of somebody who has none any more": compareFreeScorer()
  for leagues in [{england, scotland, germany}, {france, italy, spain},
                  {netherlands, belgium, portugal}]:
    test "are those of the original with " & $leagues:
      let path = leagues.seasonsFolder / spring
      if not fileExists(path): skip()
      else: check compareAwards(path) > 0
