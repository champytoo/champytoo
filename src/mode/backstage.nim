## What goes on behind the pages of a team: the game that they read and change, the rules that are
## not in `sim/` yet, and the pages that they lead to.
##
## `src/offices/` does all this; in the tests the original can.

import std/options
import ../sim/[availability, careers, games, matches, random, squads]
from ../ui/player import PlayerAction

type
  Backstage* = ref object of RootObj
    ignoresShirtClicks*: bool ## as the original does, where numbers of shirts are only dragged
  TeamPage* = enum
    ## The other pages of a team.
    squadOf, generalInfoOf, transfersOf, tacticsOf, fixturesOf, printoutOf
    applicationTo ## for the job of its manager

proc fail() {.noreturn.} = raise newException(CatchableError, "there is nothing behind this page")

method readGame*(backstage: Backstage; team: ClubId): Game {.base, gcsafe.} =
  ## The game as it is now, with the players who are made up for this team.
  fail()

method readGame*(backstage: Backstage; player: PlayerId): Game {.base, gcsafe.} =
  ## The game as it is now, with this player, even if he is made up.
  fail()

method readCareer*(backstage: Backstage; player: PlayerId): Career {.base, gcsafe.} =
  ## What a player did in each season up to now.
  fail()

method readMatch*(backstage: Backstage): Match {.base, gcsafe.} =
  ## The match that is played, if there is one.
  fail()

method readReport*(backstage: Backstage): MatchReport {.base, gcsafe.} =
  ## The same with all that is said about it.
  fail()

method settleChange*(backstage: Backstage; side: MatchSide): Option[Player] {.base, gcsafe.} =
  ## Work out what a change of a team means for the match. If the captain does not play any more
  ## somebody else becomes it, and is returned.
  fail()

method ratePlayers*(backstage: Backstage) {.base, gcsafe.} =
  ## Work out how good everybody in the match was so far.
  fail()

method playAnother*(backstage: Backstage; random: var Random) {.base, gcsafe.} =
  ## Play a match of the same day that nobody watches, if there is one left.
  fail()

method openCurrentReport*(backstage: Backstage; title: string) {.base, gcsafe.} =
  ## Show what is known of the match so far until the player leaves the page.
  fail()

method storeMatch*(backstage: Backstage; match: Match) {.base, gcsafe.} =
  ## Keep what was changed in it.
  fail()

method storeClub*(backstage: Backstage; team: ClubId; club: Club) {.base, gcsafe.} =
  ## Keep what was changed in a team.
  fail()

method markPlayers*(backstage: Backstage; marked: seq[PlayerId]) {.base, gcsafe.} =
  ## Give these players a star, and nobody else.
  fail()

method choosePhoto*(backstage: Backstage; team: ClubId) {.base, gcsafe.} =
  ## Put one of the team's photos behind the next page.
  fail()

method readMember*(backstage: Backstage; game: Game; team: ClubId; player: PlayerId;
                   topic: SquadTopic): SquadMember {.base, gcsafe.} =
  ## A player as a member of a team, with what a list about the topic needs.
  fail()

method readNews*(backstage: Backstage; team: ClubId; player: PlayerId;
                 nextMatch: Option[Fixture]): PlayerNews {.base, gcsafe.} =
  ## What is going on around a player of a team.
  fail()

method readTransferNews*(backstage: Backstage; player: PlayerId): TransferNews {.base, gcsafe.} =
  ## Who wants a player, and whether he wants to stay.
  fail()

method isUnhappy*(backstage: Backstage; player: PlayerId): bool {.base, gcsafe.} =
  ## Does he complain about something?
  fail()

method findNextMatch*(backstage: Backstage; team: ClubId; today: Date): Option[Fixture]
    {.base, gcsafe.} =
  ## The first match of a team from today on.
  fail()

method findEarlierMatch*(backstage: Backstage; team: ClubId; date: Date): Option[Fixture]
    {.base, gcsafe.} =
  ## The last match of a team up to a date.
  fail()

method isCountryPlayingSoon*(backstage: Backstage; team: ClubId; today: Date): bool
    {.base, gcsafe.} =
  ## Does a national team play in the next days?
  fail()

method listCompetitions*(backstage: Backstage; team: ClubId; withTable: bool): seq[CompetitionId]
    {.base, gcsafe.} =
  ## Those that a team is in, the most important one first; all, or only those with a table.
  fail()

method canOpenCompetition*(backstage: Backstage): bool {.base, gcsafe.} =
  ## Is there room for one more page of a competition?
  fail()

method canDeal*(backstage: Backstage): bool {.base, gcsafe.} =
  ## May a deal about a player begin now? Not while the page of another one is open.
  fail()

method open*(backstage: Backstage; action: PlayerAction; player: PlayerId) {.base, gcsafe.} =
  ## Let a person do something with a player.
  fail()

method open*(backstage: Backstage; page: TeamPage; team: ClubId) {.base, gcsafe.} =
  ## Show another page of a team until the player leaves it. The same goes for those below.
  fail()

method openCompetition*(backstage: Backstage; competition: CompetitionId) {.base, gcsafe.} =
  fail()

method openTable*(backstage: Backstage; competition: CompetitionId; team: ClubId)
    {.base, gcsafe.} =
  ## Show the table of a competition, with this team in it.
  fail()

method openRules*(backstage: Backstage; fixture: Fixture) {.base, gcsafe.} =
  ## Show how a match is decided.
  fail()

method openReport*(backstage: Backstage; report: int) {.base, gcsafe.} =
  ## Show what was written about an earlier match.
  fail()
