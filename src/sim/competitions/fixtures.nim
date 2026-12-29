## The matches that are arranged for the days to come, and those that were played this season.

import std/options
import ../[games, teams]
import ../matches/matches
export Fixture, MatchSide

type
  FixtureSearch* = object
    ## What kind of match is looked for. What is not given does not matter.
    club*: Option[ClubId]
    withNationalTeam*, withHuman*: Option[bool] ## at least one of the teams is so, or is not
    isFriendly*: Option[bool]
    competition*: Option[CompetitionId]
    round*: Option[int]
  SearchDirection* = enum
    forward, backward ## in time
  FixtureFound* = object
    ## Where a search ended, also if nothing was found.
    date*: Date
    days*: int ## after how many
    fixture*: Option[Fixture] ## none if nothing was found
  FixturesOn* = proc (date: Date; club: Option[ClubId]): seq[Fixture] {.noSideEffect, gcsafe.}
    ## The matches of a day, all or those of one club.
  LeagueUse* = enum
    ## What a day is to a division: free for a match, too near to another one, or in a pause.
    freeDay, takenDay, restDay
  LeagueDays* = proc (date: Date; division: CompetitionId): LeagueUse {.noSideEffect, gcsafe.}

const
  seasonChange = 7 ## a season goes from 16 July to 15 July
  lastDay: array[SearchDirection, int] = [15, 16]

func isPartOf(competition: CompetitionId; wanted: Competition): bool =
  ## Is it another part of the same competition, such as its last stage?
  some(competition) in wanted.otherParts

func fits(fixture: Fixture; search: FixtureSearch; game: Game): bool =
  ## Is it such a match, for whichever club?
  template isEither(expected: Option[bool]; property: untyped): bool =
    expected.isNone or property(game, fixture.teams[homeSide]) == expected.get or
      property(game, fixture.teams[awaySide]) == expected.get
  isEither(search.withNationalTeam, isNational) and isEither(search.withHuman, isLedByHuman) and
    (search.isFriendly.isNone or
     (fixture.competition in game.friendlies) == search.isFriendly.get) and
    (search.competition.isNone or fixture.competition == search.competition.get or
     fixture.competition.isPartOf(game.competitions[search.competition.get])) and
    (search.round.isNone or fixture.round == search.round.get)

func isEndOfSeason*(date: Date; direction = forward): bool =
  date.month == seasonChange and date.day == lastDay[direction]

func findNext*(search: FixtureSearch; start: Date; direction: SearchDirection;
               mostDays: Option[int]; game: Game; fixturesOn: FixturesOn): FixtureFound =
  ## The first such match from a day on, in this season and within so many days.
  result.date = start
  while true:
    for fixture in fixturesOn(result.date, search.club):
      if fixture.fits(search, game):
        result.fixture = some(fixture)
        return
    if result.date.isEndOfSeason(direction) or mostDays == some(result.days): return
    result.date = if direction == forward: result.date.dayAfter else: result.date.dayBefore
    inc result.days

func listAll*(search: FixtureSearch; start: Date; direction: SearchDirection; game: Game;
              fixturesOn: FixturesOn): seq[Fixture] =
  ## All such matches from a day on until the end of the season, or back to its beginning.
  var date = start
  result = @[]
  while true:
    for fixture in fixturesOn(date, search.club):
      if fixture.fits(search, game): result.add fixture
    if date.isEndOfSeason(direction): return
    date = if direction == forward: date.dayAfter else: date.dayBefore

func partsWith*(game: Game; competition: CompetitionId): seq[CompetitionId] =
  ## The competitions that a match of one counts for: this one, and those that it is a part of.
  result = @[]
  for id, other in game.competitions:
    if id == competition or competition.isPartOf(other): result.add id

func findOn*(search: FixtureSearch; date: Date; game: Game; fixturesOn: FixturesOn):
             Option[Fixture] =
  ## The first such match of a day.
  for fixture in fixturesOn(date, search.club):
    if fixture.fits(search, game): return some(fixture)
  none(Fixture)

func findLastResult*(search: FixtureSearch; game: Game; fixturesOn: FixturesOn):
                     array[MatchSide, int] =
  ## The goals of the last such match before today, or none at all if there was no match.
  let found = search.findNext(game.today.get, backward, none(int), game, fixturesOn)
  if found.fixture.isSome: found.fixture.get.goals else: [0, 0]

func findFirstLeg*(game: Game; fixture: Fixture; fixturesOn: FixturesOn): array[MatchSide, int] =
  ## The goals that the teams of a second leg scored in the first one, when the other was at home.
  let search = FixtureSearch(club: some(fixture.teams[awaySide]),
                             competition: some(fixture.competition),
                             round: some(fixture.round - 1))
  let goals = search.findLastResult(game, fixturesOn)
  [goals[awaySide], goals[homeSide]]
