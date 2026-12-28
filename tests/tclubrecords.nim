## What clubs have to show for their seasons, against the original's memory and rules.

import std/[options, os, random, sequtils, strutils]
import host/[club_records, computer, live_game, processor]
import io/[club_record_layouts, records]
import original_saves/[addresses, original_memory]
import sim/[club_records, games, season_books]
import world/[news, record_books]
import pairs, player, states, suites, walks, world_days

const
  seasonsBegunAt = 0xA44978'u32.listed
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
  let (teams, computer) = (@teams, days.hosted)
  days.vary(proc (memory: OriginalMemory) =
    memory.write(seasonsBegunAt, uint8(if turn mod 5 == 0: 2 else: 3))
    for number, team in teams: memory.makeBooks(team, teams.len * turn + number))
  result = 0
  for team in teams:
    let id = team
    result += days.doStep("team " & $int(id),
                          proc () = computer.call(noteBestAt, {eax: int(id)}), proc () =
      let news = News()
      days.world.noteBest(id, news)
      news.show(days.display))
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
