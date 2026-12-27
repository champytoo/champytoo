## How to get from one office to what another one does. Whoever puts the program together
## fills this in, so that no office has to know the others.

import std/options
import ../sim/[lists, matches]

type
  ShowPage* = proc () {.gcsafe.}
  Doors* = ref object
    untilBack*: proc (action: proc () {.gcsafe.}) {.gcsafe.}
      ## Do something, but come back at once when the player asks for the front menu.
    showPhoto*: proc (files: seq[string]) {.gcsafe.}
      ## Put the first of these photos that there is behind the next pages.
    showOnPhoto*: proc (files: seq[string]; page: ShowPage) {.gcsafe.}
      ## The same for one page only: then the photo from before is back.
    openSquad*: proc (team: ClubId) {.gcsafe.}
    openPlayer*: proc (player: PlayerId) {.gcsafe.}
    openManager*: proc (manager: ManagerId) {.gcsafe.}
    openClubInfo*: proc (club: ClubId) {.gcsafe.}
    openFixtures*: proc (team: ClubId) {.gcsafe.}
    openCompetition*: proc (competition: CompetitionId) {.gcsafe.}
    openTable*: proc (competition: CompetitionId; team: Option[ClubId]) {.gcsafe.}
      ## The table of a competition, or that of the group with this team.
    openReport*: proc (report: MatchReport) {.gcsafe.}
      ## What is known of a match that is over.
    payPrize*: proc (team: ClubId; competition: CompetitionId; round: int) {.gcsafe.}
      ## Give a team the money for having come so far, and tell the person who leads it.
    openSearch*: proc (team: ClubId; isShortlist: bool) {.gcsafe.}
      ## Look for players for a team, or at those whom it wants.
    decideAboutOwn*: proc (player: PlayerId) {.gcsafe.}
      ## Let the manager of a player decide something about him.
    decideAboutOther*: proc (player: PlayerId; team: ClubId) {.gcsafe.}
      ## Let the manager of this team try to get a player.
    callUp*: proc (player: PlayerId) {.gcsafe.}
      ## Let the manager of his country call him up.
    leave*: proc () {.gcsafe.} ## End the program.
    # What is open now:
    openCompetitions*: int ## pages of competitions, which open each other
    isDealing*: bool ## a page about a deal
  MissingPart* = object of CatchableError
    ## Something that nobody has put into the program yet.

proc fail(what: string) {.noreturn.} =
  raise newException(MissingPart, "the port cannot show this without the original yet: " & what)

func newDoors*(): Doors =
  ## Doors that lead nowhere yet, and say so.
  Doors(
    untilBack: proc (action: proc () {.gcsafe.}) = action(),
    showPhoto: proc (files: seq[string]) = discard,
    showOnPhoto: proc (files: seq[string]; page: ShowPage) = page(),
    openSquad: proc (team: ClubId) = fail("the page of a team"),
    openPlayer: proc (player: PlayerId) = fail("the page of a player"),
    openManager: proc (manager: ManagerId) = fail("the career of a manager"),
    openClubInfo: proc (club: ClubId) = fail("the information about a club"),
    openFixtures: proc (team: ClubId) = fail("the matches of a team"),
    openCompetition: proc (competition: CompetitionId) = fail("the page of a competition"),
    openTable: proc (competition: CompetitionId; team: Option[ClubId]) = fail("a table"),
    openReport: proc (report: MatchReport) = fail("the report of a match"),
    payPrize: proc (team: ClubId; competition: CompetitionId; round: int) =
      fail("the money for coming so far in a competition"),
    openSearch: proc (team: ClubId; isShortlist: bool) = fail("the search for players"),
    decideAboutOwn: proc (player: PlayerId) = fail("what to do with an own player"),
    decideAboutOther: proc (player: PlayerId; team: ClubId) = fail("an offer for a player"),
    callUp: proc (player: PlayerId) = fail("the call for a country"),
    leave: proc () = fail("the end of the program"))
