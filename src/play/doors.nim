## How one part of the game gets something done that belongs to another part.
##
## From the page of a team the player gets to its competition, and from there to other teams. If
## each page imported the other, neither could be understood or tested alone. So both only know
## these doors, and call `doors.openCompetition(id)` or `doors.openSquad(team)`. When the game is
## put together, each door is connected with the routine behind it: see `whole_game.nim` and
## `shown_world.nim`. A test can put something else behind a door, or leave it closed.

import std/options
import ../sim/lists
import ../sim/managers/manager_tables
import ../sim/matches/matches

type
  ShowPage* = proc () {.gcsafe.}
  Doors* = ref object
    untilBack*: proc (action: proc () {.gcsafe.}) {.gcsafe.}
      ## Do something, but come back at once when the player asks for the front menu.
    showPhoto*: proc (files: seq[string]) {.gcsafe.}
      ## Put the first of these photos that there is behind the next pages.
    showOnPhoto*: proc (files: seq[string]; page: ShowPage) {.gcsafe.}
      ## The same for one page only: then the photo from before is back.
    playOnPhoto*: proc (files: seq[string]; match: ShowPage) {.gcsafe.}
      ## The same for a match: whatever is looked at until its end has the same photo.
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
    payForPlace*: proc (team: ClubId; amount: float; competition: CompetitionId; place: int)
        {.gcsafe.} ## The same for its place in a table, from 1.
    enterHallOfFame*: proc (people: seq[BestManager]) {.gcsafe.}
      ## Give people the places among the best managers of all games that they have earned.
    openSearch*: proc (team: ClubId; isShortlist: bool) {.gcsafe.}
      ## Look for players for a team, or at those whom it wants.
    decideAboutOwn*: proc (player: PlayerId) {.gcsafe.}
      ## Let the manager of a player decide something about him.
    decideAboutOther*: proc (player: PlayerId; team: ClubId) {.gcsafe.}
      ## Let the manager of this team try to get a player.
    callUp*: proc (player: PlayerId) {.gcsafe.}
      ## Let the manager of his country call him up.
    applyForJob*: proc (person: ManagerId; team: ClubId) {.gcsafe.}
      ## Let a person ask a team for the job of its manager.
    quitGame*: proc () {.gcsafe.} ## End the game, and go back to the first menu.
    quitProgram*: proc () {.gcsafe.}
    # What is open now:
    openCompetitions*: int ## pages of competitions, which open each other
    isDealing*: bool ## a page about a deal
  MissingPart* = object of CatchableError
    ## Something that nobody has put into the program yet.

proc fail(what: string) = raise newException(MissingPart, what)

proc newDoors*(refuse: proc (what: string) {.gcsafe.} = fail): Doors =
  ## Doors that lead nowhere yet. `refuse` learns what is missing behind one that somebody tries.
  proc close(what: string) =
    refuse("This is not finished yet: " & what & ".")
  Doors(
    untilBack: proc (action: proc () {.gcsafe.}) = action(),
    showPhoto: proc (files: seq[string]) = discard,
    showOnPhoto: proc (files: seq[string]; page: ShowPage) = page(),
    playOnPhoto: proc (files: seq[string]; match: ShowPage) = match(),
    openSquad: proc (team: ClubId) = close("the page of a team"),
    openPlayer: proc (player: PlayerId) = close("the page of a player"),
    openManager: proc (manager: ManagerId) = close("the career of a manager"),
    openClubInfo: proc (club: ClubId) = close("the information about a club"),
    openFixtures: proc (team: ClubId) = close("the matches of a team"),
    openCompetition: proc (competition: CompetitionId) = close("the page of a competition"),
    openTable: proc (competition: CompetitionId; team: Option[ClubId]) = close("a table"),
    openReport: proc (report: MatchReport) = close("the report of a match"),
    payPrize: proc (team: ClubId; competition: CompetitionId; round: int) =
      close("the money for coming so far in a competition"),
    payForPlace: proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
      close("the money for a place in a table"),
    enterHallOfFame: proc (people: seq[BestManager]) = close("the hall of fame"),
    openSearch: proc (team: ClubId; isShortlist: bool) = close("the search for players"),
    decideAboutOwn: proc (player: PlayerId) = close("what to do with an own player"),
    decideAboutOther: proc (player: PlayerId; team: ClubId) = close("an offer for a player"),
    callUp: proc (player: PlayerId) = close("the call for a country"),
    applyForJob: proc (person: ManagerId; team: ClubId) = close("an application for a job"),
    quitGame: proc () = close("the way back to the first menu"),
    quitProgram: proc () = close("the end of the program"))

proc close*(doors: Doors) = doors[] = Doors()[]
  ## The game is over: let go of all that is behind the doors. Much of it knows the doors in turn,
  ## so nobody would free it.

template whileDealing*(doors: Doors; action: untyped) =
  ## Show a page about a deal. Meanwhile the pages of players offer no other one.
  doors.isDealing = true
  try: action
  finally: doors.isDealing = false
