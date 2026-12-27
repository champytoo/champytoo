## Where the calendar of the season is kept: what the rules need to know to arrange a match, what
## they change, and the pages that this leads to.
##
## As long as the original is there, it keeps all this.

import ../sim/[fixtures, games, matches, random]
export fixtures, games, matches

type FixtureOffice* = ref object of RootObj
  fixturesOn*: FixturesOn ## the matches of a day, with their teams as they are now in the game
  leagueDays*: LeagueDays

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is in the fixture office")

method game*(office: FixtureOffice): lent Game {.base, gcsafe.} =
  ## The game, in which only what was refreshed is certain to be as it is now. The competitions and
  ## all that is not in a list always are.
  fail()

method refresh*(office: FixtureOffice; teams: openArray[ClubId]) {.base, gcsafe.} =
  ## Know these teams as they are now.
  fail()

method refreshGrounds*(office: FixtureOffice) {.base, gcsafe.} =
  ## The same for all teams.
  fail()

method readRandom*(office: FixtureOffice): Random {.base, gcsafe.} =
  ## Where chance is.
  fail()

method storeRandom*(office: FixtureOffice; random: Random) {.base, gcsafe.} = fail()

method addFixture*(office: FixtureOffice; fixture: Fixture) {.base, gcsafe.} =
  ## Put a match behind the others of its day.
  fail()

method changeFixture*(office: FixtureOffice; fixture: Fixture) {.base, gcsafe.} =
  ## Keep what was changed about a match.
  fail()

method removeFixture*(office: FixtureOffice; fixture: Fixture) {.base, gcsafe.} =
  ## Take a match out of the list of its day. Another one gets its place there.
  fail()

method orderFixtures*(office: FixtureOffice; date: Date; order: seq[int]) {.base, gcsafe.} =
  ## Put the matches of a day in another order, given by the places that they have now.
  fail()

method takeNamedGround*(office: FixtureOffice): Option[ClubId] {.base, gcsafe.} =
  ## The ground that a competition has chosen for the next match, if it did. Only one match gets it.
  fail()

method moveRound*(office: FixtureOffice; competition: CompetitionId; round: int; home: ClubId)
    {.base, gcsafe.} =
  ## Play a round on any ground in the country of a team from now on.
  fail()

method noteLastMatch*(office: FixtureOffice; competition: CompetitionId; date: Date)
    {.base, gcsafe.} =
  ## Keep when the last match of a competition is, of those arranged so far.
  fail()

method readProgress*(office: FixtureOffice; team: ClubId; competition: CompetitionId): Progress
    {.base, gcsafe.} =
  ## How far a team has come in a competition so far.
  fail()

method storeProgress*(office: FixtureOffice; team: ClubId; competition: CompetitionId;
                      progress: Progress) {.base, gcsafe.} = fail()

method payPrize*(office: FixtureOffice; team: ClubId; competition: CompetitionId; round: int)
    {.base, gcsafe.} =
  ## Give a team the money for having come so far.
  fail()

method showDraw*(office: FixtureOffice; competition: CompetitionId) {.base, gcsafe.} =
  ## Show all matches that were drawn for a round.
  fail()
