## What goes on behind the pages of a match: the game that they read and change, and the pages that
## they lead to.
##
## `src/offices/` does all this; in the tests the original can.

import std/options
import ../sim/[games, matches, random]

type
  Backstage* = ref object of RootObj
  TeamPage* = enum
    ## The pages of a team that a match leads to.
    squadOf

proc fail() {.noreturn.} = raise newException(CatchableError, "there is nothing behind this page")

method readGame*(backstage: Backstage; team: ClubId): Game {.base, gcsafe.} =
  ## The game as it is now, with the players who are made up for this team.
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

method findNextMatch*(backstage: Backstage; team: ClubId; today: Date): Option[Fixture]
    {.base, gcsafe.} =
  ## The first match of a team from today on.
  fail()

method open*(backstage: Backstage; page: TeamPage; team: ClubId) {.base, gcsafe.} =
  ## Show a page of a team until the player leaves it.
  fail()

method openRules*(backstage: Backstage; fixture: Fixture) {.base, gcsafe.} =
  ## Show how a match is decided.
  fail()
