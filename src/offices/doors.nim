## How to get from the work of one office to what another one does. Whoever puts the program
## together fills this in, so that no office has to know the others.

import ../sim/[lists, matches]

type
  OpenTeam* = proc (team: ClubId) {.gcsafe.}
  Doors* = ref object
    untilBack*: proc (action: proc () {.gcsafe.}) {.gcsafe.}
      ## Do something, but come back at once when the player asks for the front menu.
    showPhoto*: proc (files: seq[string]) {.gcsafe.}
      ## Put the first of these photos that there is behind the next pages.
    openSquad*: OpenTeam
    openCompetition*, openTable*: proc (competition: CompetitionId) {.gcsafe.}
    openReport*: proc (report: MatchReport) {.gcsafe.}
      ## Show what is known of a match that is over.
    payPrize*: proc (team: ClubId; competition: CompetitionId; round: int) {.gcsafe.}
      ## Give a team the money for having come so far, and tell the person who leads it.
    openSearch*: proc (team: ClubId; isShortlist: bool) {.gcsafe.}
      ## Look for players for a team, or at those whom it wants already.
    leave*: proc () {.gcsafe.} ## Say goodbye and end the program.

proc newDoors*(): Doors =
  ## All of them are closed: whoever goes through one that nobody has opened gets an error.
  proc fail() {.noreturn.} = raise newException(CatchableError, "nobody has opened this door")
  Doors(
    untilBack: proc (action: proc () {.gcsafe.}) = fail(),
    showPhoto: proc (files: seq[string]) = fail(),
    openSquad: proc (team: ClubId) = fail(),
    openCompetition: proc (competition: CompetitionId) = fail(),
    openTable: proc (competition: CompetitionId) = fail(),
    openReport: proc (report: MatchReport) = fail(),
    payPrize: proc (team: ClubId; competition: CompetitionId; round: int) = fail(),
    openSearch: proc (team: ClubId; isShortlist: bool) = fail(),
    leave: proc () = fail())
