## The state of a game without the original, and whether it makes sense.

import std/[options, sequtils, strutils]
import helpers/[differences, invented_worlds, suites]
import io/season_layouts
import original_saves/[game_reader, history_reader, original_memory]
import sim/[games, lists]
import sim/competitions/rounds
import world/[bookkeeping, game_store, player_facts, soundness, worlds]

# --- A world ---

const
  (tuesday, wednesday) = (Date(year: 1998, month: 3, day: 10), Date(year: 1998, month: 3, day: 11))
  cup = CompetitionId(3)
  (arsenal, chelsea, leeds) = (ClubId(1), ClubId(2), ClubId(3))

func match(home, away: ClubId; date = tuesday): Fixture =
  Fixture(date: date, competition: cup, teams: [home, away], ground: home)

func calendarOfThree(): Calendar =
  result = Calendar()
  for (home, away) in [(arsenal, chelsea), (chelsea, leeds), (leeds, arsenal)]:
    result.add match(home, away)

func homeTeams(fixtures: seq[Fixture]): seq[ClubId] = fixtures.mapIt(it.teams[homeSide])

func isNumbered(fixtures: seq[Fixture]): bool =
  fixtures.mapIt(it.place) == toSeq(0 .. fixtures.high)

suite "the calendar of a world":
  test "has the matches of each day in their order":
    let calendar = calendarOfThree()
    check calendar.fixturesOn(tuesday).homeTeams == @[arsenal, chelsea, leeds]
    check calendar.fixturesOn(tuesday, some(leeds)).homeTeams == @[chelsea, leeds]
    check calendar.fixturesOn(wednesday).len == 0
  test "fills a gap with the last match":
    var calendar = calendarOfThree()
    calendar.remove(tuesday, place = 0)
    check calendar.fixturesOn(tuesday).homeTeams == @[leeds, chelsea]
    check calendar.fixturesOn(tuesday).isNumbered
  test "gives matches another order":
    var calendar = calendarOfThree()
    calendar.order(tuesday, @[2, 0, 1])
    check calendar.fixturesOn(tuesday).homeTeams == @[leeds, arsenal, chelsea]
    check calendar.fixturesOn(tuesday).isNumbered
  test "keeps a result, and what a day is to a division":
    var calendar = calendarOfThree()
    var played = calendar.fixturesOn(tuesday)[1]
    played.isPlayed = true
    calendar.change(played)
    check calendar.fixturesOn(tuesday).mapIt(it.isPlayed) == @[false, true, false]
    calendar.setUse(wednesday, cup, takenDay)
    check calendar.useOf(wednesday, cup) == takenDay
    check calendar.useOf(tuesday, cup) == freeDay

func contender(team: ClubId): Contender = Contender(team: some(team))

suite "a cup of a world":
  test "has as many ties as there are pairs of teams in it":
    let campaign = Campaign(draw: @[
      Tie(home: contender(arsenal), away: contender(chelsea)),
      Tie(home: contender(leeds)), Tie()])
    check campaign.ties.len == 1
    check campaign.contenders.mapIt(it.team) == @[some(arsenal), some(leeds), none(ClubId)]
    var competition = Competition(rounds: @[CompetitionRound(stage: semiFinal)])
    check campaign.hasInRound(chelsea, competition)
    check not campaign.hasInRound(leeds, competition)
    competition.rounds[0].stage = groupStage
    competition.groups = 1
    check campaign.hasInRound(leeds, competition)

suite "the past of a club":
  test "keeps the cups that it was in":
    var book: SeasonBook
    book.league.points = 78
    book.cups[4] = CupFinish(season: some(1997), ending: lastRound,
                             round: CompetitionRound(stage: quarterFinal))
    book.cups[7] = CupFinish(season: some(1997), ending: winners)
    let page = book.toPage
    check page.cups.mapIt(int(it.competition)) == @[4, 7]
    check page.toBook.league == book.league
    for number, cup in page.toBook.cups:
      check (cup.season, cup.ending) == (book.cups[number].season, book.cups[number].ending)
    check page.toBook.cups[4].round.stage == quarterFinal

suite "the difference of two worlds":
  func worldWithTwo(): World =
    result = World()
    for wage in [500.0, 700.0]: result.game.players.add Player(wage: wage, secondName: "Adams")
    result.names.note SharedName(text: "Adams")

  test "is none if they are the same":
    check findDifference(worldWithTwo(), worldWithTwo()) == ""
  test "says where it is":
    let (one, other) = (worldWithTwo(), worldWithTwo())
    other.game.players[PlayerId(1)].wage = 700.5
    check findDifference(one, other) == ".game.players[1].wage: 700.0 is not 700.5"
    one.game.players[PlayerId(0)].club = some(leeds)
    check findDifference(one, other) == ".game.players[0].club: true is not false"
    one.names.note SharedName(text: "Wright")
    other.game = one.game
    check findDifference(one, other) == ".names.names.len: 2 is not 1"

suite "the books of a world":
  test "are where they were after the market, whatever happens there":
    let world = World()
    world.game.players.add Player(secondName: "Adams")
    try:
      world.withMarket(market):
        market.game.players[PlayerId(0)].wage = 900
        raise newException(ValueError, "the market breaks down")
    except ValueError: discard
    check world.game.players.len == 1
    check world.game.players[PlayerId(0)].wage == 900
  test "say that rules have the game when somebody looks for it, or wants to borrow it too":
    let world = World()
    world.game.clubs.add Club()
    world.game.players.add Player()
    world.clubAnnals.add ClubAnnals()
    world.playerAnnals.add PlayerAnnals()
    world.withMarket(market):
      expect AssertionDefect: discard world.lendGame
      expect AssertionDefect: discard world.readPlayer(PlayerId(0))
      check market.game.clubs.len == 1
    check world.readPlayer(PlayerId(0)) == Player()
    var other = Game()
    expect AssertionDefect: world.takeBackGame(other)
    check world.game.clubs.len == 1
  test "have the latest of a manager first, and forget nothing":
    const seasons = mostNotes + 2 # two more than the original has room for
    let world = World()
    world.game.clubs.add Club()
    world.game.clubs.add Club(manager: some(ManagerId(0)))
    world.game.today = some(tuesday)
    world.managerNotes.add @[]
    for season in 1 .. seasons:
      world.game.seasonsBegun = season
      world.noteInCareer(world.game, arsenal, CareerNote(event: soldPlayer))
    let notes = world.managerNotes[ManagerId(0)]
    check notes.len == seasons
    check (notes[0].season, notes[^1].season) == (seasons, 1)
    check (notes[0].team, notes[0].date) == (some(arsenal), tuesday)

# --- Soundness ---
# A world in which something leads nowhere is told from a good one.

func findSquad(game: Game): ClubId =
  ## A club with players and a manager.
  for id, club in game.clubs:
    if club.manager.isSome and club.squadSize > 0: return id
  raise newException(KeyError, "there is no such club")

suite "the reports of a world":
  func addReport(world: World; player: PlayerId) =
    var report = MatchReport()
    report.names[homeSide][1] = ReportedName(firstName: "Ada", secondName: "Lovelace",
                                             player: some(player))
    world.reports.add report

  test "keep the names of players who have left, but do not lead to whoever has their numbers":
    let world = World()
    for player in 3 .. 4: world.addReport(PlayerId(player))
    world.letGo(@[PlayerId(3)])
    world.addReport(PlayerId(3)) # somebody else by now
    template nameIn(number: int): ReportedName = world.readReport(number).names[homeSide][1]
    check nameIn(1).secondName == "Lovelace" and nameIn(1).player.isNone
    check nameIn(2).player == some(PlayerId(4))
    check nameIn(3).player == some(PlayerId(3))

  test "stay as they are for a copy of the world, and are not there twice":
    let world = newInventedWorld(luck = Random(state: 7))
    proc findRoomOfCopy(): int =
      let used = getOccupiedMem()
      let copy = world.copy("")
      result = getOccupiedMem() - used
      doAssert copy.toFile.len > 0 # so that it is still there
    let room = findRoomOfCopy()
    for _ in 1 .. 1000: world.addReport(PlayerId(3))
    check findRoomOfCopy() - room < 1000 * 200 # of the thousand or more bytes of each
    let before = readSavedGame(world.toSavedGame("before"))
    let copy = world.copy("before")
    world.letGo(@[PlayerId(3)])
    check findDifference(readSavedGame(copy.toFile.join), before) == ""
    check findDifference(readSavedGame(world.toSavedGame("after")), before) != ""

suite "a sound world":
  let world = newInventedWorld(luck = Random(state: 7))
  let division = world.game.leagues[england].divisions[0]
  let team = world.game.findSquad

  template faultWith(place, value: untyped): string =
    ## What is wrong while one thing is different.
    let before = place
    place = value
    let fault = world.findFault
    place = before
    fault

  test "has nothing that leads nowhere":
    check world.findFault == ""
  test "has everybody and everything that something points to":
    template club: untyped = world.game.clubs[team]
    let path = ".game.clubs[" & $team & "]"
    check faultWith(club.manager, some(ManagerId(999))) ==
      path & ".manager: there is no ManagerId 999"
    check faultWith(club.division, some(CompetitionId(-1))) ==
      path & ".division: there is no CompetitionId -1"
    check faultWith(club.squad[0], none(PlayerId)) == path & ".squad: nobody is at 0"
    let gone = some(PlayerId(world.game.players.len))
    check faultWith(club.squad[0], gone) == path & ".squad[0]: there is no PlayerId " & $gone.get
    check faultWith(club.squad[club.squadSize], gone) == "" # behind the squad
    check faultWith(club.squadSize, 99) == path & ".squadSize: it is 99"
    check faultWith(club.captain, 17) == path & ": there is no shirt 17"
    let never = some(Date(year: 1997, month: 13, day: 1))
    check faultWith(world.lastSave, never).startsWith ".lastSave"
  test "has sums that are numbers":
    for sum in [NaN, Inf, -1e300]:
      check faultWith(world.game.clubs[team].cash, sum).endsWith ".cash: it cannot be " & $sum
  test "has a day":
    check faultWith(world.game.today, none(Date)) == ".game.today: it is missing"
  test "has matches of rounds that there are, and their reports":
    let today = world.game.today.get
    world.game.competitions[division].rounds.setLen(1)
    template matches: untyped = world.calendar.days[today.month][today.day].fixtures
    let fixture = Fixture(date: today, competition: division, teams: [team, team], ground: team)
    check faultWith(matches, @[fixture]) == ""
    var late, reported = fixture
    late.round = 99
    reported.report = some(1)
    check faultWith(matches, @[late]).endsWith ".round: there is no round 99"
    check faultWith(matches, @[reported]).endsWith ".report: there is no report 1"
  test "can have reports of players who were made up for the match":
    let gone = PlayerId(world.game.players.len + 5)
    var report: MatchReport
    report.names[homeSide][1].player = some(gone)
    world.reports.add report
    check world.findFault == ""
    check faultWith(world.formerGuests, @[Guest(id: gone)]) == ""

# --- From the original's memory ---
# What is read out of the original's memory, when the values are where the original has them.

suite "the memory of the original":
  test "has the season of a club, and the best of all its seasons, in the record of the club":
    let memory = newOriginalMemory()
    let club = ClubId(7)
    for (start, year) in [(season_layouts.thisSeasonAt, 97), (allSeasonsAt, 95)]:
      memory.write(club.placeOf.address + uint32(start), int16(year))
    check memory.readSeason(club).league.season == some(1997)
    check memory.readBest(club).league.season == some(1995)
