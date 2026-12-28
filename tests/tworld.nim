## The state of a game without the original.
##
## Needs nothing of the original.

import std/[options, sequtils]
import sim/lists
import sim/competitions/rounds
import differences, suites
import world/[bookkeeping, worlds]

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
  test "have the latest of a manager first, and forget nothing":
    let world = World()
    world.game.clubs.add Club()
    world.game.clubs.add Club(manager: some(ManagerId(0)))
    world.game.today = some(tuesday)
    world.managerNotes.add @[]
    for season in 1 .. 502:
      world.game.seasonsBegun = season
      world.noteInCareer(world.game, arsenal, CareerNote(event: soldPlayer))
    let notes = world.managerNotes[ManagerId(0)]
    check notes.len == 502
    check (notes[0].season, notes[^1].season) == (502, 1)
    check (notes[0].team, notes[0].date) == (some(arsenal), tuesday)
