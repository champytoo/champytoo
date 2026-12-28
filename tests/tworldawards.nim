## Who gets the awards in a world, against the original.

import std/[options, os, sequtils]
import made_up_awards, states, suites, world_days
import host/[live_game, market_bridge, original_front_office, processor]
import mode/football_year
import offices/[own_awards, own_people, own_year_office]
import original_saves/original_memory
import sim/[honors, squads]
import world/season_records
from player import computer
from walks import appoint, brentford, chelsea

const
  spring = "1998-05"
  oldMistakes = {foulPlayAward, rareEuropeanMatches}

proc praise(memory: OriginalMemory) =
  ## Let all people who play have done better than all other managers.
  let game = memory.readGame
  for human in game.humans.items:
    var manager = game.managers[human.manager]
    (manager.points, manager.monthPoints) = (1_000_000, 100_000)
    memory.writeManager(human.manager, manager)

proc appointTwo(memory: OriginalMemory) =
  memory.appoint(chelsea, 0)
  memory.appoint(brentford, 1)
  memory.praise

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

func findBest(world: World): PlayerId =
  ## Whom the writers have chosen in England.
  let winner = world.trophies.seasons[0].countries[england].players[byWriters]
  result = PlayerId(0)
  for id, player in world.game.players:
    if (player.firstName, player.secondName) == (winner.firstName, winner.secondName) and
        player.club == some(winner.club):
      result = id

proc release(days: WorldDays; people: OwnPeople; player: PlayerId) =
  ## Let a club do without a player.
  let freeTransfer = days.world.game.freeTransfer.get
  days.compareStep("the release", releaseAt, registers = @[(eax, int(player)),
                                                           (edx, int(freeTransfer))],
                   own = proc () =
    people.onNewMarket: people.market.release(player, freeTransfer, people.books))

proc compareFreeWinners() =
  ## Let clubs release the best scorer and the player of the year before they get their awards. A
  ## person leads the club of the latter, and is the manager of the year.
  let days = newWorldDays(seasonFolder / spring)
  let people = newPeople(days.world, days.display, oldMistakes)
  template game: untyped = days.world.game
  template awards: untyped = days.world.trophies.seasons[0].countries[england]
  days.compareStep("the awards before", giveAnnualAwardsAt, proc () = people.giveAnnualAwards)
  let best = days.world.findBest
  let scorer = days.world.findScorer(game.leagues[england].divisions[0])
  let (bestClub, scorersClub) = (game.players[best].club.get, game.players[scorer].club.get)
  days.vary(proc (memory: OriginalMemory) =
    memory.appoint(bestClub, 0)
    memory.praise)
  for player in deduplicate([best, scorer]): days.release(people, player)
  check days.compareStep("the awards", giveAnnualAwardsAt, proc () = people.giveAnnualAwards) > 1
  let topScorer = awards.divisions[0].topScorer
  check topScorer.secondName == game.players[scorer].secondName
  check topScorer.club == scorersClub
  check awards.players[byWriters].secondName == game.players[best].secondName
  check awards.players[byWriters].club == bestClub
  days.close

suite "the awards of a world":
  test "are those of the original when nobody plays":
    check compareAwards(seasonFolder / spring) > 0
  test "are those of the original when people win some":
    check compareAwards(seasonFolder / spring, appointTwo) > 6
  test "name the last club of those who have none any more": compareFreeWinners()
  for leagues in [{england, scotland, germany}, {france, italy, spain},
                  {netherlands, belgium, portugal}]:
    test "are those of the original with " & $leagues:
      let path = leagues.seasonsFolder / spring
      if not fileExists(path): skip()
      else: check compareAwards(path) > 0

  test "honors a fair club, and a player who was good more than once":
    const month = "1997-10"
    if not fileExists(seasonFolder / month): skip()
    else:
      let game = restoreFrom(seasonFolder / month).computer.memory.readGame
      proc countPoints(club: ClubId): int =
        result = 0
        for player in game.clubs[club].squadPlayers:
          result += game.players[player].domesticSeason.discipline
      let fairest = game.findFairest(england, rewardsFouls = false).get
      let dirtiest = game.findFairest(england, rewardsFouls = true).get
      for id, club in game.clubs:
        if club.division.isSome and club.division.get in game.leagues[england].divisions:
          check fairest.countPoints <= id.countPoints
          check dirtiest.countPoints >= id.countPoints
      let best = game.players[game.findBestEuropean.get]
      let lucky = game.players[game.findBestEuropean(countsRareMatches = true).get]
      check lucky.europeanSeason.games == 1
      check best.europeanSeason.games > 3
