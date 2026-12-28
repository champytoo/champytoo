## What goes on behind the menus: the game that they are about, and all that they lead to.
##
## `src/offices/` does this; in the tests the original can.

import std/options
import ../sim/[games, manager_tables, team_kinds, transfers]
import ../ui/display

type
  FrontOffice* = ref object of RootObj
    display*: Display
    keepsWrongYear*: bool ## in the lists of transfers, once the player has gone back beyond January
    writesWrongPlaces*: bool ## `111st` and the like, as the original does
    overflowsTrust*: bool ## After much success the job of a manager is less safe.
    hasChoices*: bool ## Can the player see what was decided before the game began?
    lacksSpace*: bool ## Nobody can join once 400 managers have been in the game.
  OfficePage* = enum
    ## The pages that belong to no team or competition.
    monthlyAwardsPage, annualAwardsPage, transfersPage

proc fail() {.noreturn.} = raise newException(CatchableError, "there is nothing behind this menu")

method readGame*(office: FrontOffice): Game {.base, gcsafe.} =
  ## The game as it is now.
  fail()

method untilRecalled*(office: FrontOffice; action: proc () {.gcsafe.}) {.base, gcsafe.} =
  ## Do something, but come back at once when the player asks for the front menu.
  fail()

method clearDesk*(office: FrontOffice) {.base, gcsafe.} =
  ## Forget what earlier pages have left: players who were made up, and offers to managers.
  fail()

method noteTurn*(office: FrontOffice) {.base, gcsafe.} =
  ## The player goes on: remember the date.
  fail()

method chooseTeam*(office: FrontOffice; kind: var TeamKind): Option[ClubId] {.base, gcsafe.} =
  ## Let the player choose a team, beginning with this kind; it becomes the kind shown last.
  fail()

method open*(office: FrontOffice; page: OfficePage) {.base, gcsafe.} =
  ## Show a page until the player leaves it. The same goes for those below.
  fail()

method readTransfers*(office: FrontOffice): seq[Transfer] {.base, gcsafe.} =
  ## The transfers of the last twelve months, as they came.
  fail()

method openSearch*(office: FrontOffice; team: ClubId; isShortlist: bool) {.base, gcsafe.} =
  ## Show the search for players for a team, or whom it wants already.
  fail()

method openSquad*(office: FrontOffice; team: ClubId) {.base, gcsafe.} =
  fail()

method openBoard*(office: FrontOffice; team: ClubId) {.base, gcsafe.} =
  ## Show what the board or the association thinks of the team's manager.
  fail()

method openCompetition*(office: FrontOffice; competition: CompetitionId) {.base, gcsafe.} =
  fail()

method openPlayerTables*(office: FrontOffice; competition: CompetitionId) {.base, gcsafe.} =
  ## Show the best players of a competition.
  fail()

method chooseVacantTeam*(office: FrontOffice; number: int): Option[ClubId] {.base, gcsafe.} =
  ## Let a new person choose a team to begin at, who is the one with this number.
  fail()

method addManager*(office: FrontOffice; game: Game; team: ClubId; manager: Manager)
    {.base, gcsafe.} =
  ## Let a new person lead a team, with all that this means for its manager so far.
  fail()

method releaseManager*(office: FrontOffice; team: ClubId) {.base, gcsafe.} =
  ## The manager of a team has given up the job.
  fail()

method readBestManagers*(office: FrontOffice): seq[BestManager] {.base, gcsafe.} =
  ## The hall of fame of all games that are over.
  fail()

method storeRetirement*(office: FrontOffice; game: Game; free: HumanId) {.base, gcsafe.} =
  ## Keep that somebody has retired, whose number was `free`.
  fail()

method storeHoliday*(office: FrontOffice; human: HumanId; isOnHoliday: bool) {.base, gcsafe.} =
  fail()

method save*(office: FrontOffice; isSilent: bool) {.base, gcsafe.} =
  ## Save the game. If that is silent, nobody is there to be told.
  fail()

method keepPreferences*(office: FrontOffice) {.base, gcsafe.} =
  ## Remember what the player has changed on the display, for all games.
  fail()

method quit*(office: FrontOffice) {.base, gcsafe.} =
  ## Say goodbye and end the program.
  fail()
