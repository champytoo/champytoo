## What clubs do and have done in a world, with the pages about it, against the original's.

import std/[algorithm, options, os, random, sequtils, strutils]
import helpers/[busy_clubs, competition_visits, displays, known_runs, pairs, player, prepared_teams,
                states, suites, walks, world_days]
import host/[addresses, computer, live_game, processor, slots]
import io/[bytes, records, season_layouts]
import original_saves/[game_reader, original_memory]
import play/doors
import play/days/[club_days, everybody, season_end]
import play/teams/opened_pages
import play/transfers/market_days
import sim/[calendar, teams]
import sim/clubs/[club_history, club_records]
import sim/competitions/european_cups
import sim/managers/manager_tables
import sim/transfers/transfer_windows
import ui/[club_info, lettering, records]
import world/game_store
import sim/games except Player

# --- Days of clubs ---
# What the days bring to the clubs of a world, against the same in the original.

proc unsettle(memory: OriginalMemory) =
  ## Let people lead some clubs, and every third player be as unhappy where he is as one can be,
  ## and easily hurt. Every fifth of these has come too late to play this season.
  const (leastSettled, mostProne) = (-100, 20)
  let game = memory.readGame
  var people = 0
  for team in [arsenal, barcelona, chelsea]:
    if game.clubs[team].manager.isNone: continue
    memory.appoint(team, people)
    inc people
  for id, player in game.players:
    if int(id) mod 3 > 0: continue
    var changed = player
    changed.settled = leastSettled
    changed.attributes[injuryProneness] = mostProne
    memory.writePlayer(id, changed)
    if int(id) mod 5 == 0: memory.barFromCups(id)

proc callFamous(memory: OriginalMemory) =
  ## Let the lower divisions of England, which are played, be those of other countries that have
  ## money from television.
  const
    (englishFirstAt, englishSecondAt, englishThirdAt) = (0xA4492B'u32, 0xA4492C'u32, 0xA4492D'u32)
    (scottishFirstAt, germanFirstAt, frenchFirstAt) = (0xA4493E'u32, 0xA44931'u32, 0xA4492E'u32)
  for (other, own) in [(scottishFirstAt, englishFirstAt), (germanFirstAt, englishSecondAt),
                       (frenchFirstAt, englishThirdAt)]:
    memory.write(other.listed, memory.read(own.listed, int8))
  memory.write(seasonCountAt, 1'u8)

proc compareClubs(path: string; dates: openArray[Date];
                  vary: proc (memory: OriginalMemory) = nil): int {.discardable.} =
  ## Returns how many pages there were.
  let days = newWorldDays(path, proc (memory: OriginalMemory) =
    memory.unsettle
    if vary != nil: memory.vary)
  let people = newPeople(days.world, days.display, pageBugs)
  result = 0
  for date in dates:
    days.goTo(date)
    result += days.compareStep($date, passClubDayAt, proc () = people.letClubsLive)
  days.close

proc compareDeadlines(dates: openArray[Date]): int =
  ## Returns how much news there was.
  let days = newWorldDays(seasonFolder / "1998-03", unsettle)
  let people = newPeople(days.world, days.display, pageBugs)
  result = 0
  for date in dates:
    days.goTo(date)
    result += days.compareStep($date, goShoppingAt, proc () =
      people.tellDeadlines
      people.letClubsShop)
  days.close

suite "the days of the clubs of a world":
  comparedTest "are those of the original on Sundays, and at the ends of months":
    compareClubs(findState("1998-02"), [Date(day: 22, month: 2, year: 1998),
      Date(day: 28, month: 2, year: 1998), Date(day: 30, month: 11, year: 1997),
      Date(day: 5, month: 7, year: 1998)], callFamous)
  comparedTest "are those of the original when season tickets are sold":
    compareClubs(stateFolder / "seasons" / "netherlands-belgium-portugal" / "1997-08",
                 [Date(day: 31, month: 8, year: 1997)])
  comparedTest "are those of the original when all plan the next season":
    compareClubs(stateFolder / "seasons" / "france-italy-spain" / "1998-05",
                 [Date(day: 25, month: 5, year: 1998), Date(day: 31, month: 5, year: 1998)])
  comparedTest "bring the news of deadlines, once for each country":
    check compareDeadlines([Date(day: 13, month: 3, year: 1998),
      Date(day: 26, month: 3, year: 1998), Date(day: 27, month: 3, year: 1998),
      Date(day: 28, month: 3, year: 1998), Date(day: 21, month: 5, year: 1998),
      Date(day: 1, month: 1, year: 1998), Date(day: 30, month: 1, year: 1998)]) == 5

suite "deadlines for transfers":
  test "tell when clubs may change players again, unless the original's bug is kept":
    let player = restoreFrom(seasonFolder / "1998-05", originalOnly)
    var game = player.computer.memory.readGame
    player.close
    for (country, day, month, before) in [(england, 21, 5, none(DeadlineNews)),
                                          (spain, 21, 5, none(DeadlineNews)),
                                          (spain, 1, 1, some(reopened))]:
      game.today = some(Date(day: day, month: month, year: 1998))
      let nation = game.leagues[country].nations[0]
      check game.findDeadlineNews(nation) == some(reopened)
      check game.findDeadlineNews(nation, forgetsReopening = true) == before

# --- The pages of clubs ---
# The pages about what clubs and countries have done, from a world against the original's.
#
# When a person opens them, the original writes the news of new records over a page that is half
# finished. The port has a page for each, so both read that news first here.

const
  clubInfoAt = 0x79174'u32
  arsenalClub = ClubId(592)
  juventus = ClubId(1159) ## of a league that is not played
  nobodysClub = ClubId(3)
  step = 47 ## for not looking at all clubs

proc lookAround(pages: Pair; where: string) =
  ## Press every button of every topic.
  for topic in [competitionTopic, attendanceTopic, resultTopic, playerTopic, transferTopic,
                recordsAndFinances]:
    pages.press(ord(topic), where & ", " & $topic)
    for number in pages.port.controlNumbers:
      if number in firstChoiceTarget ..< managerTarget:
        pages.press(number, where & ", " & $topic & ", " & $number)

proc open(visit: Visit; club: ClubId; look: proc (pages: Pair; where: string)) =
  ## Look at what a club has done.
  let (days, doors, where) = (visit.days, visit.doors, "club " & $club)
  days.comparePage(where, clubInfoAt,
                   proc () = days.world.showClubInfo(days.display, doors, club, forgetsJuly = true),
                   @[(eax, int(club))], proc (pages: Pair) = pages.look(where))

proc readFirstGame(): Game =
  let player = restore(mainMenu)
  result = player.computer.memory.readGame
  player.close

proc letLeadLater(memory: OriginalMemory) =
  ## Let a person lead Arsenal when there have been some seasons.
  memory.passSeasons
  memory.employ("Arsenal")

proc openBusy(club: ClubId) =
  ## Look at a club in whose past much has happened.
  let visit = newVisit(severalManagers.makePath,
                       proc (memory: OriginalMemory) = memory.keepBusy(club))
  visit.days.giveLongPast(club)
  discard visit.days.noteBest(club)
  visit.open(club, lookAround)
  visit.days.close

suite "the pages of a world about what clubs have done":
  comparedTest "are the original's during a season and after it":
    for month in ["1997-08", "1998-05", "1998-08"]:
      let visit = newVisit(seasonFolder / month)
      for club in [arsenalClub, brentford, juventus, ClubId(720), ClubId(120)]:
        visit.open(club, lookAround)
      visit.days.close

  comparedTest "are the original's when much has happened":
    for club in [arsenalClub, juventus, nobodysClub]: openBusy(club)
    openBusy(readFirstGame().leagues[england].nations[0])

  comparedTest "are the original's for somebody who leads the club and has heard of its records":
    let visit = newVisit(seasonFolder / "1998-05", letLeadLater)
    check visit.days.noteBest(arsenalClub) > 0
    visit.open(arsenalClub, lookAround)
    visit.days.close

  test "tell first what is better than ever, but only who leads the club":
    for (month, tells) in {"1997-08": false, "1998-05": true}:
      let player = restoreFrom(seasonFolder / month, originalOnly)
      letLeadLater(player.computer.memory)
      let world = player.computer.readWorld
      let display = newQuietDisplay(readGameFonts().measure, isRead = true)
      player.close
      proc countPages(club: ClubId): int =
        let before = display.count
        world.showClubInfo(display, newDoors(), club, forgetsJuly = true)
        display.count - before
      check countPages(brentford) == 1
      check (countPages(arsenalClub) > 1) == tells
      check countPages(arsenalClub) == 1 # as they are no news any more

  comparedTest "have the photo of each ground":
    let visit = newVisit(mainMenu.makePath)
    for number in countup(0, visit.game.clubs.len - 1, step):
      visit.open(ClubId(number), proc (pages: Pair; where: string) = discard)
    visit.days.close

  test "give a win in the July after the season the right year":
    let game = readFirstGame()
    let win = ScoreRecord(occasion: Occasion(day: 12, month: 7, season: 1997), goalsFor: 3)
    for (forgetsJuly, year) in [(false, "98"), (true, "97")]:
      let text = game.describeRecord(arsenalClub, ClubHistory(), SeasonBook(biggestWin: win),
                                     highestWin, ofAllSeasons, forgetsJuly)
      check text.get.occasion.endsWith("Jul " & year)

# --- The books ---
# The last day of a season for the books of a world, against the original.

const
  managerPoints = 0x1EFDCF'u32.listed
  managerSize = 0x27
  lateSeason = 20'u8 ## in which records are news, and the oldest seasons are forgotten
  awardsKept = 14 ## of so many seasons
  season = 1997
  enough = 2 ## people
  ratings = 0x81'u32 ## of a country, for each year

proc fillAwards(memory: OriginalMemory) =
  ## There were awards in each of the last seasons.
  for number in 0 ..< awardsKept:
    memory.write(pastAwardsAt + uint32(number * annualAwardsSize + seasonPlace),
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
  memory.write(seasonCountAt, lateSeason)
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
  days.hosted.standInFor(showProgressAt, proc (computer: Computer; registers: Registers): int32 = 0)
  let store = newGameStore(newFolder())
  store.bestManagers = days.hosted.memory.readBestManagers
  result = days.compareStep("the end of the books", closeBooksAt, proc () =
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
      memory.appoint(arsenal, 2)
      memory.fillAwards
      memory.varyRatings
      memory.earnFame) > 0

# --- Records ---
# What clubs have to show for their seasons, against the original's memory and rules.

const
  situations = 7 ## for each of the teams, in each month

proc readBlock(memory: OriginalMemory; club: ClubId; start: int): string =
  memory.readBytes(club.placeOf.address + uint32(start), seasonBookSize)

type Records = object
  ## Something to make up records with. They are so close to each other that many are equal.
  chance: Rand
  memory: OriginalMemory
  game: Game

proc makeOccasion(records: var Records; season: int): Occasion =
  template chance: untyped = records.chance
  let cup = CompetitionId(chance.rand(1 ..< records.game.competitions.len))
  let rounds = records.game.competitions[cup].rounds.len
  Occasion(day: chance.rand(1 .. 28), month: chance.rand(1 .. 12), season: season,
           competition: cup, round: (if rounds > 0: chance.rand(0 ..< rounds) else: 0),
           opponent: ClubId(chance.rand(100 .. 900)))

proc makeNames(records: var Records): HolderNames =
  let pick = PlayerId(records.chance.rand(2000))
  result = HolderNames(first: int(pick) * 3 + 1, second: int(pick) * 5 + 1)

proc makeBook(records: var Records; season: int): SeasonBook =
  ## What a club did in a season, which may be nothing at all.
  template chance: untyped = records.chance
  template few(): int = max(0, chance.rand(-1 .. 2))
  if chance.rand(4) > 0:
    result.league.season = some(season)
    result.league.division = CompetitionId(few())
    result.league.position = 1 + few()
    result.league.points = chance.rand(0 .. 90)
  for crowd in [addr result.records.crowds.biggest, addr result.records.crowds.smallest]:
    crowd[] = CrowdRecord(occasion: records.makeOccasion(season), crowd: 990 * few() + few())
  result.records.crowds.season = season
  result.records.crowds.matches = few()
  result.records.crowds.sum = result.records.crowds.matches * 700 * few() + few()
  for score in [addr result.biggestWin, addr result.biggestDefeat]:
    score[] = ScoreRecord(occasion: records.makeOccasion(season), goalsFor: few(),
                          goalsAgainst: few(), ground: ClubId(few()))
  for best in result.records.seasons.mitems:
    best = SeasonRecord(season: season, number: few(), names: records.makeNames)
  result.records.bestAverage = AverageRecord(season: season, games: few(), ratingSum: 7 * few(),
                                             names: records.makeNames)
  result.records.goalsInMatch = MatchRecord(occasion: records.makeOccasion(season), goals: few(),
                                            names: records.makeNames)
  for fee in [addr result.dearestPurchase, addr result.dearestSale]:
    let names = records.makeNames
    fee[] = FeeRecord(firstName: names.first, secondName: names.second, exchanges: few(),
                      date: some(Date(day: 1 + few(), month: 5, year: season)),
                      otherClub: some(ClubId(few())), newClub: some(ClubId(few())),
                      fee: 750_500.0 * float(few()))

proc makeBooks(memory: OriginalMemory; team: ClubId; seed: int) =
  ## Let a team have made-up books.
  var records = Records(chance: initRand(seed + 1), memory: memory, game: memory.readGame)
  var season = records.makeBook(1998)
  let best = records.makeBook(if seed mod 2 == 0: 1998 else: 1997)
  if seed mod 3 == 0: # the same people improve what they did
    for feat, record in best.records.seasons: season.records.seasons[feat].names = record.names
    season.records.bestAverage.names = best.records.bestAverage.names
  var club = memory.readClub(team)
  club.matchesPlayed = seed mod 7
  memory.writeClub(team, club)
  for (start, book) in [(thisSeasonAt, season), (allSeasonsAt, best)]:
    var bytes = memory.readBlock(team, start)
    bytes.writeFields(book)
    memory.writeBytes(team.placeOf.address + uint32(start), bytes)

proc compareNews(days: WorldDays; teams: openArray[ClubId]; turn: int): int =
  ## Note the records of teams with made-up books in both, and read the news. Returns how many
  ## pages there were.
  let teams = @teams
  days.vary(proc (memory: OriginalMemory) =
    memory.write(seasonCountAt, uint8(if turn mod 5 == 0: 2 else: 3))
    for number, team in teams: memory.makeBooks(team, teams.len * turn + number))
  result = 0
  for team in teams: result += days.noteBest(team)
  days.compareWorlds("the books of turn " & $turn)

suite "the seasons of clubs":
  test "have all that the original keeps of them":
    let player = restoreFrom(seasonFolder / "1998-07", originalOnly)
    let computer = player.computer
    var champions, runners = 0
    for id in 0 ..< computer.memory.countClubs:
      for start in [thisSeasonAt, allSeasonsAt]:
        let expected = computer.memory.readBlock(ClubId(id), start)
        var book: SeasonBook
        expected.readFields(book)
        var written = '\0'.repeat(seasonBookSize)
        written.writeFields(book)
        checkpoint $id & " " & $start
        check written == expected
        champions += ord(book.league.season.isSome and book.league.position == 1)
        runners += book.cups.countIt(it.ending == runnersUp)
    player.close
    check champions > 0 and runners > 0

  test "go down among the best by the original's rules":
    var pages = 0
    for month in ["1997-10", "1998-06"]: # in the middle of a season and after it
      let days = newWorldDays(seasonFolder / month)
      check days.compareNews([chelsea], 1) == 0 # as nobody leads the club
      let england = days.world.game.specialNations[theEnglish].get
      let teams = [arsenal, brentford, england]
      days.vary(proc (memory: OriginalMemory) =
        for human, team in teams: memory.appoint(team, human))
      for turn in 0 ..< situations: pages += days.compareNews(teams, turn)
      days.close
    check pages > 100
