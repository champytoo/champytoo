## Where competitions are kept: their tables, who takes part, and what somebody gets out of them.
##
## `src/offices/` keeps all this; in the tests the original can.

import ../sim/[career_notes, competition_past, cup_draws, games, random,
    season_books, tables]
import ../ui/page
import european_places, fixture_office

export career_notes.CareerEvent, competition_past, games, season_books, tables

type
  CompetitionOffice* = ref object of RootObj
    fixtures*: FixtureOffice ## where the matches are arranged
    places*: PlaceOffice ## where it is known who may play in Europe
    letsBannedHolderPlay*: bool ## as the original did, see `dropBanned`
    mixesUpHosts*: bool ## of friendly matches, as the original did, see `findOffer`
  LastFinal* = object
    winner*, second*: ClubId
  Rewards* = object
    ## What a competition has for those who do well.
    photo*: string ## to show with the winner; empty if any will do
    perPoint*, forWinner*: float
  Spot* = object
    ## A line in one of the tables of a competition, all counted from 0.
    competition*: CompetitionId
    group*, line*: int

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody keeps the competitions")

method begin*(office: CompetitionOffice) {.base, gcsafe.} =
  ## Forget what was known of the game, as something may have changed.
  fail()

method game*(office: CompetitionOffice): var Game {.base, gcsafe.} =
  ## The game. Of the teams, only those that were refreshed are as they are now. The competitions
  ## and all that is not in a list always are.
  fail()

method readGame*(office: CompetitionOffice): Game {.base, gcsafe.} =
  ## The whole game as it is now, for pages.
  fail()

method printTable*(office: CompetitionOffice; competition: CompetitionId; group: int)
    {.base, gcsafe.} =
  ## Put a table on paper.
  fail()

method refresh*(office: CompetitionOffice; team: ClubId) {.base, gcsafe.} =
  ## Know a team, who leads it and its players as they are now.
  fail()

method refreshClubs*(office: CompetitionOffice) {.base, gcsafe.} =
  ## Know all clubs as they are now, but not by name.
  fail()

method refreshGround*(office: CompetitionOffice; team: ClubId) {.base, gcsafe.} =
  ## Know a club and where it plays.
  fail()

method storeCompetition*(office: CompetitionOffice; competition: CompetitionId) {.base, gcsafe.} =
  ## Keep what was changed about a competition.
  fail()

method store*(office: CompetitionOffice; team: ClubId) {.base, gcsafe.} =
  ## Keep what was changed about them.
  fail()

method readTable*(office: CompetitionOffice; competition: CompetitionId; group = 0): LeagueTable
    {.base, gcsafe.} = fail()

method storeTable*(office: CompetitionOffice; competition: CompetitionId; group: int;
                   table: LeagueTable) {.base, gcsafe.} = fail()

method storeFate*(office: CompetitionOffice; spot: Spot; fate: Fate) {.base, gcsafe.} = fail()

method readExpectedPlace*(office: CompetitionOffice; team: ClubId; competition: CompetitionId): int
    {.base, gcsafe.} =
  ## What place a team should reach, or 0.
  fail()

method storeExpectedPlace*(office: CompetitionOffice; team: ClubId; competition: CompetitionId;
                           place: int) {.base, gcsafe.} = fail()

method findStanding*(office: CompetitionOffice; team: ClubId): int {.base, gcsafe.} =
  ## How good and how rich a team is.
  fail()

method startSeason*(office: CompetitionOffice; competition: CompetitionId;
                    entrants: seq[ClubId]) {.base, gcsafe.} =
  ## Clear a competition with its tables, and note who takes part.
  fail()

method readEntrants*(office: CompetitionOffice; competition: CompetitionId): seq[ClubId]
    {.base, gcsafe.} =
  ## Who takes part in a competition.
  fail()

method addEntrant*(office: CompetitionOffice; competition: CompetitionId; team: ClubId)
    {.base, gcsafe.} =
  ## Note one more who takes part.
  fail()

method enterDraw*(office: CompetitionOffice; competition: CompetitionId; teams: seq[ClubId])
    {.base, gcsafe.} =
  ## Let teams wait to be drawn, behind those that do already.
  fail()

method beginRound*(office: CompetitionOffice; cup: CompetitionId; round: int) {.base, gcsafe.} =
  ## Go to another round with half of the teams.
  fail()

method beginKnockout*(office: CompetitionOffice; cup: CompetitionId; round: int;
                      teams: seq[ClubId]) {.base, gcsafe.} =
  ## Go on after the groups with those who have come through.
  fail()

method replaceEntrants*(office: CompetitionOffice; cup: CompetitionId; teams: seq[ClubId])
    {.base, gcsafe.} =
  ## Put those who take part in another order.
  fail()

method endDraws*(office: CompetitionOffice; cup: CompetitionId) {.base, gcsafe.} =
  ## After the final nobody is left to be drawn.
  fail()

method readContenders*(office: CompetitionOffice; cup: CompetitionId): seq[Contender]
    {.base, gcsafe.} =
  ## Who waits to be drawn.
  fail()

method readTies*(office: CompetitionOffice; cup: CompetitionId): seq[Tie] {.base, gcsafe.} =
  ## Who was drawn against whom in this round.
  fail()

method storeTies*(office: CompetitionOffice; cup: CompetitionId; ties: seq[Tie])
    {.base, gcsafe.} = fail()

method noteArranged*(office: CompetitionOffice; cup: CompetitionId; tie: int) {.base, gcsafe.} =
  ## Remember that the match of a tie, by its number from 0, is in the calendar.
  fail()

method storeSeeds*(office: CompetitionOffice; cup: CompetitionId; seeds: seq[Seed])
    {.base, gcsafe.} =
  ## Name those who do not meet each other.
  fail()

method readSeeds*(office: CompetitionOffice; cup: CompetitionId): seq[Seed] {.base, gcsafe.} =
  fail()

method countLateEntrants*(office: CompetitionOffice): int {.base, gcsafe.} =
  ## How many clubs enter the English League Cup late because they play in Europe.
  fail()

method chooseHostGrounds*(office: CompetitionOffice; competition: CompetitionId)
    {.base, gcsafe.} =
  ## Decide where a tournament is played.
  fail()

method readHostGrounds*(office: CompetitionOffice): seq[ClubId] {.base, gcsafe.} = fail()

method readLosers*(office: CompetitionOffice; cup: CompetitionId): array[MatchSide, ClubId]
    {.base, gcsafe.} =
  ## Who has lost the semi-finals.
  fail()

method forgetLosers*(office: CompetitionOffice; cup: CompetitionId) {.base, gcsafe.} = fail()

method forgetInternationals*(office: CompetitionOffice) {.base, gcsafe.} =
  ## Begin to count anew what players do for their countries in two seasons.
  fail()

method storeLateEntrants*(office: CompetitionOffice; count: int) {.base, gcsafe.} = fail()

method readLastFinal*(office: CompetitionOffice; competition: CompetitionId): LastFinal
    {.base, gcsafe.} =
  ## Who was first and second when a competition was last over.
  fail()

method isOpen*(office: CompetitionOffice; date: Date; division: CompetitionId): bool
    {.base, gcsafe.} =
  ## Can a division play on a day?
  fail()

method reserveDay*(office: CompetitionOffice; date: Date; division: CompetitionId; isPause: bool)
    {.base, gcsafe.} =
  ## Keep a division from playing on a day: because of another match, or a pause in which its clubs
  ## have no other matches either.
  fail()

method readRandom*(office: CompetitionOffice): Random {.base, gcsafe.} = fail()

method storeRandom*(office: CompetitionOffice; random: Random) {.base, gcsafe.} = fail()

method noteInCareer*(office: CompetitionOffice; team: ClubId; event: CareerEvent;
                     facts: seq[int]) {.base, gcsafe.} =
  ## Write something down about the manager of a team, if it has one, with numbers about it.
  fail()

method payForPlace*(office: CompetitionOffice; team: ClubId; amount: float;
                    competition: CompetitionId; place: int) {.base, gcsafe.} =
  ## Give a club money for the place, counted from 1, that it has reached.
  fail()

method choosePhoto*(office: CompetitionOffice; photo: Photo) {.base, gcsafe.} =
  ## Take a photo for the pages from now on, if there is one of this name.
  fail()

method findTeamNamed*(office: CompetitionOffice; name: string): Option[ClubId] {.base, gcsafe.} =
  ## A club, if this game has it.
  fail()

method findCountryNamed*(office: CompetitionOffice; name: string): ClubId {.base, gcsafe.} =
  ## Its national team.
  fail()

method releaseManager*(office: CompetitionOffice; team: ClubId) {.base, gcsafe.} =
  ## Let the manager of a team go. One who plays himself leaves as a player too.
  fail()

method limitWage*(office: CompetitionOffice; team: ClubId): float {.base, gcsafe.} =
  ## What a club may pay a player for a week.
  fail()

method keepHistory*(office: CompetitionOffice; competition: CompetitionId; winner, second: ClubId;
                    hasFinal = false; isShared = false) {.base, gcsafe.} =
  ## Write the winner of the season into the history of a competition, or both teams of a final that
  ## nobody has won.
  fail()

method readRewards*(office: CompetitionOffice; competition: CompetitionId): Rewards
    {.base, gcsafe.} = fail()

method putFirst*(office: CompetitionOffice; cup: CompetitionId; winner, loser: ClubId; count: int)
    {.base, gcsafe.} =
  ## Let the winner have the better one of their two places among so many teams that wait to play.
  fail()

method noteLoser*(office: CompetitionOffice; cup: CompetitionId; team: ClubId) {.base, gcsafe.} =
  ## Remember who has lost, for the match between the two that lose the semi-finals.
  fail()

method readSeason*(office: CompetitionOffice; team: ClubId): SeasonBook {.base, gcsafe.} =
  ## The books of a team for this season.
  fail()

method storeSeason*(office: CompetitionOffice; team: ClubId; book: SeasonBook)
    {.base, gcsafe.} = fail()

method notePointsForCountry*(office: CompetitionOffice; team: ClubId; points: int)
    {.base, gcsafe.} =
  ## Count a match towards the places that its country gets in Europe.
  fail()
