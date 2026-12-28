## What clubs have to show for their seasons, against the original's memory and rules.

import std/[options, os, random, sequtils, strutils]
import host/[club_records_bridge, computer, live_game, processor]
import io/[club_record_layouts, records]
import original_saves/[addresses, original_memory]
import sim/[club_records, games, season_books]
import pairs, player, states, suites, walks

const
  seasonsBegunAt = 0xA44978'u32.listed
  situations = 14 ## for each of the teams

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

proc prepare(seed: int; team: ClubId; hasHuman: bool): proc (memory: OriginalMemory) =
  ## Let a team have made-up books.
  result = proc (memory: OriginalMemory) =
    if hasHuman: memory.appoint(team, 0)
    memory.write(seasonsBegunAt, uint8(if seed mod 5 == 0: 2 else: 3))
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

proc compareNews(month: string; team: ClubId; seed: int; hasHuman = true): int =
  ## Note the records in both, and read the news. Returns how many pages there were.
  let where = month & ", team " & $int(team) & ", situation " & $seed
  var pair = newPair(seasonFolder / month, prepare(seed, team, hasHuman))
  pair.ignoresAnswers = true
  pair.begin(noteBestAt, {eax: int(team)}, where)
  result = 0
  while pair.original.answer[].isNone:
    inc result
    pair.press(doneControl, where & ", page " & $result)
  pair.compareEverything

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
    let player = restoreFrom(seasonFolder / "1997-10", originalOnly)
    let england = player.computer.memory.readGame.specialNations[theEnglish].get
    player.close
    for turn in 0 ..< situations:
      for i, (month, team) in [("1998-06", arsenal), ("1997-10", brentford), ("1998-06", england)]:
        pages += compareNews(month, team, seed = 3 * turn + i)
    check pages > 100
    check compareNews("1998-06", chelsea, 1, hasHuman = false) == 0
