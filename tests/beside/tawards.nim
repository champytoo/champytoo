## Awards and the best players of a world, given and shown, against the original.

import std/[options, os, sequtils]
import helpers/[known_runs, menu_days, pairs, player, prepared_teams, states, suites, world_days]
import host/[addresses, live_game, processor]
import io/season_layouts
import original_saves/[competition_reader, original_memory]
import play/[doors, everybody]
import play/competitions/competition_pages
import play/days/[awards, football_year]
import play/teams/[opened_pages, team_pages]
import sim/competitions/awards
import sim/teams/squads
import world/record_books
import sim/competitions/standings as tables
import sim/games except Player
import sim/teams except Player
import world/worlds except Player
from helpers/walks import appoint, brentford, chelsea

# --- The best players ---
# The tables of the best players of a competition in a world, against the original's.

const
  playerTablesAt = 0x5E120'u32
  (previousPage, nextPage, firstPlayer, firstClub) = (0, 1, 2, 3)

proc readTable(pages: Pair; where: string): int =
  ## Go to the last page of the table that is open, and leave it. Returns how many pages there are.
  if pages.ours.controlNumbers.len == 1: # there is no table
    pages.press(doneControl, where & ", no table")
    return 0
  result = 1
  pages.press(previousPage, where & ", before the first page")
  while true:
    let before = pages.ours.pictureChecksum
    pages.press(nextPage, where & ", after page " & $result)
    if pages.ours.pictureChecksum == before: break
    inc result
  if result > 1: pages.press(previousPage, where & ", back")
  pages.press(doneControl, where & ", the end")

proc openTables(menus: MenuDays; name: FamousCompetition; look: proc (pages: Pair)) =
  let id = menus.world.game.famous[name]
  menus.days.comparePage($name, playerTablesAt, proc () =
    menus.parts.menus.showPlayerTables(id), @[(eax, int(id))], look)

proc readTables(menus: MenuDays; name: FamousCompetition): seq[int] =
  ## Returns how many pages each table has.
  let lengths = new seq[int]
  menus.openTables(name, proc (pages: Pair) =
    for table in PlayerTable:
      pages.press(ord(table), $name & ", " & $table)
      lengths[].add pages.readTable($name & ", " & $table))
  lengths[]

suite "the best players of a competition in a world":
  comparedTest "are the original's in leagues and in the great competitions":
    var lengths: seq[int]
    for (month, names) in [("1997-08", @[englishFirst, worldCup, uefaCup]),
                           ("1998-03", @[englishThird, faCup, worldCupQualifiers])]:
      let menus = newMenuDays(seasonFolder / month)
      for name in names: lengths.add menus.readTables(name)
      menus.close
    check 0 in lengths and 2 in lengths and lengths.max > 3

  comparedTest "are marked if a person leads them, and lead to their pages":
    let menus = newMenuDays(seasonFolder / "1998-03", proc (memory: OriginalMemory) =
      memory.employ("Arsenal", "Man Utd", "Liverpool"))
    menus.openTables(englishPremier, proc (pages: Pair) =
      pages.press(ord(byGoals), "goals")
      for control in [firstPlayer, firstClub]:
        pages.press(control, "a page")
        pages.press(doneControl, "back from it")
      discard pages.readTable("goals"))
    menus.close

# --- Made up awards ---
# Made-up awards and seasons in the original's memory, so that the pages about them and their rules
# meet all kinds of leagues, winners and players.

const
  entriesAt = 0x8D'u32 ## in the record of a player, a byte for each competition
  divisionCount = 0x40
  thisSeasonAt = 0xA3B62C'u32.listed
  monthlyAt = 0x10E070'u32.listed
  nameCount = 20000
  leagueChoices* = [@[england], @[scotland, england], @[italy, spain],
                    @[germany, france, netherlands], @[belgium, portugal, scotland]]
  inOrder* = [portugal, belgium, netherlands, spain, france, germany, england, italy, scotland]
    ## The first of them that has winners is shown when no person leads a club there.

proc letPlay*(memory: OriginalMemory; countries: seq[Country]) =
  ## Let these leagues be played, with English divisions where they have none.
  ## The clubs there are from all of these countries.
  var played: set[Country]
  for country in countries: played.incl country
  memory.writePlayedLeagues(played)
  let game = memory.readGame
  for id, club in game.clubs:
    if club.division.isNone or club.division.get notin game.leagues[england].divisions: continue
    var changed = club
    changed.nation = some(game.nationOf(countries[int(id) mod countries.len]))
    memory.writeClub(id, changed)
  for i in 0 ..< divisionCount:
    let place = competitionNumbersAt + uint32(i)
    if int(memory.read(place, uint8)) in [0, 255]:
      memory.write(place, uint8(game.leagues[england].divisions[i mod 4]))

proc fillAwards(memory: OriginalMemory; start: Address; year: int) =
  ## Let a season have all kinds of winners.
  let clubs = memory.countClubs
  var turn = 31 * year
  proc next(limit: int): int =
    turn = (turn * 1103 + 12345) mod 1_000_003
    turn mod limit
  proc number(offset, limit: int) = memory.write(start + uint32(offset), int32(next(limit)))
  memory.write(start, uint8(year))
  for (offset, limit) in [(1, nameCount), (5, nameCount), (9, clubs)]: number(offset, limit)
  for i in 0 ..< 108: number(13 + 4 * i, if i mod 36 < 24: nameCount else: clubs)
  for i in 0 ..< 48:
    let place = 0x1BD + 25 * i
    memory.write(start + uint32(place), int8(next(45)))
    for part in 0 ..< 6: number(place + 1 + 4 * part, if part mod 3 == 2: clubs else: nameCount)
  for i in 0 ..< 12: memory.write(start + uint32(0x66D + 2 * i), int16(next(clubs)))

proc fillSeasons*(memory: OriginalMemory) =
  ## Most of the last seasons have awards, but the last two are from before the first season.
  let year = int(memory.read(seasonAt, uint8))
  memory.write(firstSeasonAt, uint8(year - 12))
  memory.fillAwards(thisSeasonAt, year)
  for n in 1 .. 14:
    if n != 4: memory.fillAwards(pastAwardsAt + uint32((n - 1) * annualAwardsSize), year - n)

proc fillMonths*(memory: OriginalMemory) =
  ## Let every month have winners, but not in Germany nor in some divisions.
  let game = memory.readGame
  for month in 1 .. 12:
    for i in 0 ..< 48:
      let place = monthlyAt + uint32((month - 1) * 0xC0 + 4 * i)
      let isMissing = i div 4 > 8 or awardOrder[i div 4] == germany or
        not game.leagues[awardOrder[i div 4]].isPlayed or (month * 5 + i) mod 11 == 0
      memory.write(place, if isMissing: -1'i16 else: int16((month * 37 + i * 11) mod 90))
      memory.write(place + 2, int16((month * 53 + i * 17) mod memory.countClubs))

proc playSeason*(memory: OriginalMemory; seed: int) =
  ## Let everybody have played a season, some in Europe or for their country, and all managers have
  ## points. Many are from the countries that are played: without a young player from there the
  ## original gives up. Whoever plays for a club in a division has to do with that.
  var turn = seed
  proc next(limit: int): int =
    turn = (turn * 1103 + 12345) mod 1_000_003
    turn mod limit
  proc playMatches(most: int): PlayingRecord =
    let games = next(most + 1)
    PlayingRecord(games: games, goals: next(games + 1), assists: next(games div 2 + 1),
                  ratingSum: games * (5 + next(4)) + next(games + 1), bestMan: next(3),
                  yellowCards: next(9), redCards: next(4), discipline: next(40))
  let game = memory.readGame
  var played: seq[ClubId]
  var divisions: seq[(CompetitionId, seq[ClubId])]
  for league in game.leagues:
    if league.isPlayed:
      played.add league.nations[0]
      for division in league.divisions: divisions.add (division, memory.readEntrants(division))
  for id, player in game.players:
    var changed = player
    changed.domesticSeason = playMatches(38)
    changed.europeanSeason = if next(3) == 0: playMatches(12) else: PlayingRecord()
    changed.nationalSeason = if next(3) == 0: playMatches(12) else: PlayingRecord()
    changed.season = changed.domesticSeason + changed.europeanSeason
    if next(4) == 0:
      changed.nation = some(played[next(played.len)])
      changed.born.year = game.today.get.year - [21, 22, 24, 25, 25][next(5)]
    memory.writePlayer(id, changed)
    for (division, teams) in divisions:
      if player.club.isSome and player.club.get in teams:
        memory.write(id.placeOf.address + entriesAt + uint32(division), uint8(next(9) != 0))
  for id, manager in game.managers:
    var changed = manager
    changed.points = next(400) - 50 + (if manager.human.isSome: 200 * next(2) else: 0)
    changed.monthPoints = next(90) - 20 + (if manager.human.isSome: 60 * next(2) else: 0)
    memory.writeManager(id, changed)

# --- Giving awards ---
# Who gets the awards in a world, against the original.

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
  let year = newPeople(days.world, days.display, oldMistakes).newWorldYear
  result = 0
  for (step, listing) in {awardsOfMonthAreGiven: giveMonthlyAwardsAt,
                          awardsOfMonthAreShown: showMonthlyAwardsAt,
                          awardsOfYearAreGiven: giveAnnualAwardsAt,
                          awardsOfYearAreShown: showAnnualAwardsAt,
                          awardsOfYearAreGiven: giveAnnualAwardsAt}:
    let step = step
    result += days.compareStep($step, listing, proc () = year.perform(step))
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

proc release(days: WorldDays; people: People; player: PlayerId) =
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

# --- The pages of awards ---
# Awards of all kinds in a world, given and shown, against the original.

const
  allViews = 8
  nextCountry = 8
  firstManager = 10 ## of those that can be clicked
  awardMonths = [8, 12, 8, 9, 1] ## for each choice of leagues

type AwardDays = object
  days: WorldDays
  people: People

proc newAwardDays(state: State): AwardDays =
  let days = newWorldDays(state.makePath)
  let doors = newDoors()
  let teamPages = days.world.newTeamPages(days.display, doors)
  doors.openManager = proc (manager: ManagerId) = teamPages.showManager(manager)
  days.openBy(doors)
  AwardDays(days: days,
            people: newPeople(days.world, days.display, {foulPlayAward, rareEuropeanMatches}))

proc lookAtSeasons(awards: AwardDays; leagues: seq[Country]; views = allViews) =
  ## See the awards of each country.
  let people = awards.people
  awards.days.comparePage($leagues, showAnnualAwardsAt, proc () = people.showAnnualAwards, @[],
                          proc (pages: Pair) =
    for country in leagues:
      for view in 0 ..< views: pages.press(view, "view " & $view & " of " & $country)
      if leagues.len > 1: pages.press(nextCountry, "the country after " & $country))

proc lookAtMadeUpSeasons(awards: AwardDays; leagues: seq[Country]; views = allViews) =
  awards.days.vary(proc (memory: OriginalMemory) =
    memory.letPlay(leagues)
    memory.fillSeasons)
  awards.lookAtSeasons(leagues, views)

proc lookAtMonths(awards: AwardDays; month: int; leagues: seq[Country]) =
  ## See the managers of each country, and the page of one of them.
  let people = awards.people
  awards.days.vary(proc (memory: OriginalMemory) =
    memory.letPlay(leagues)
    memory.write(todaysMonthAt, uint8(month))
    memory.fillMonths)
  awards.days.comparePage($leagues, showMonthlyAwardsAt, proc () = people.showMonthlyAwards, @[],
                          proc (pages: Pair) =
    for turn, country in leagues:
      let managers = pages.original.controls.mapIt(it.number).filterIt(
        it in firstManager ..< doneControl)
      if managers.len > 0:
        pages.press(managers[turn mod managers.len], "a manager of " & $country)
        pages.press(doneControl, "back from the manager")
      if leagues.len > 1: pages.press(nextCountry, "the country after " & $country))

proc give(awards: AwardDays; choice: int; listing: Address; month: int;
          own: proc (people: People) {.nimcall, gcsafe.}): int =
  ## Let everybody have played a season, and return how many messages there were.
  let people = awards.people
  awards.days.vary(proc (memory: OriginalMemory) =
    memory.letPlay(leagueChoices[choice])
    memory.write(todaysMonthAt, uint8(month))
    memory.playSeason(choice))
  awards.days.compareStep("the awards of " & $leagueChoices[choice], listing,
                          proc () = people.own)

suite "made-up awards of a world":
  test "are shown as by the original in every season, and before there are any":
    let awards = newAwardDays(severalManagers)
    awards.lookAtSeasons(@[england])
    for leagues in leagueChoices: awards.lookAtMadeUpSeasons(leagues)
    awards.days.close
  test "are shown first of the country that the original chooses when nobody plays":
    let awards = newAwardDays(unattended)
    for i in 1 .. inOrder.high:
      awards.lookAtMadeUpSeasons(@[inOrder[i], inOrder[i - 1]], views = 1)
    awards.days.close
  test "are shown as by the original in every month":
    let awards = newAwardDays(severalManagers)
    for choice, leagues in leagueChoices: awards.lookAtMonths(choice + 6, leagues)
    awards.days.close
  test "of a year go to those whom the original honors":
    let awards = newAwardDays(severalManagers)
    var messages = 0
    for choice in 0 .. leagueChoices.high:
      messages += awards.give(choice, giveAnnualAwardsAt, 7, giveAnnualAwards)
    check messages > 3
    awards.days.close
  test "of a month go to those whom the original honors":
    let awards = newAwardDays(severalManagers)
    var messages = 0
    for choice, month in awardMonths:
      messages += awards.give(choice, giveMonthlyAwardsAt, month, giveMonthlyAwards)
    check messages > 2
    awards.days.close
