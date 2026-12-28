## What there is to ask and to do about the jobs of managers, for the days on which boards decide.

import ../sim/[boards, games, job_market, joining, random]
import ../ui/display
export boards, display, games, job_market, joining, random

type
  JobMarket* = ref object of RootObj
    display*: Display
    keepsSlips*: bool
      ## The answer of a person who should let a player manage another team counts the wrong way
      ## round.
    namesDirectors*: bool ## The papers write that countries have directors.
    overflowsTrust*: bool ## After much success the job of a manager is less safe.

proc fail() {.noreturn.} = raise newException(CatchableError, "there are no boards")

method game*(market: JobMarket): var Game {.base, gcsafe.} = fail()

method countTeams*(market: JobMarket): int {.base, gcsafe.} = fail()

method readRandom*(market: JobMarket): Random {.base, gcsafe.} = fail()

method storeRandom*(market: JobMarket; random: Random) {.base, gcsafe.} = fail()

method look*(market: JobMarket; team: ClubId) {.base, gcsafe.} =
  ## Get to know how a team, its manager and its country are now.
  fail()

method store*(market: JobMarket; team: ClubId) {.base, gcsafe.} =
  ## Keep what has changed in a team.
  fail()

method readNames*(market: JobMarket; team: ClubId; id: ManagerId) {.base, gcsafe.} =
  ## Find out what a team and a manager are called.
  fail()

method readNames*(market: JobMarket; player: PlayerId) {.base, gcsafe.} = fail()

method readCandidates*(market: JobMarket) {.base, gcsafe.} =
  ## Get to know what a board has to know of all managers.
  fail()

method findOutlook*(market: JobMarket; team: ClubId): Outlook {.base, gcsafe.} =
  ## What the board of a team may still hope for.
  fail()

method readFinances*(market: JobMarket; club: ClubId) {.base, gcsafe.} =
  ## Find out what a board tells about the money of its club.
  fail()

method noteEnd*(market: JobMarket; team: ClubId; hasResigned: bool) {.base, gcsafe.} =
  ## Write down that the manager of a team is about to go.
  fail()

method dismiss*(market: JobMarket; team: ClubId) {.base, gcsafe.} =
  ## Take the job from the manager of a team.
  fail()

method engage*(market: JobMarket; team: ClubId; id: ManagerId) {.base, gcsafe.} =
  ## Give a manager the job at a team that has none, and write that down.
  fail()

method hasLeftLately*(market: JobMarket; id: ManagerId; team: ClubId): bool {.base, gcsafe.} =
  ## Does a team remember that a manager had to go?
  fail()

method listPeople*(market: JobMarket; team: ClubId; answer: JobAnswer): seq[HumanId]
    {.base, gcsafe.} =
  ## Who has said this about the job at a team.
  fail()

method noteAnswer*(market: JobMarket; person: HumanId; team: ClubId; answer: JobAnswer)
    {.base, gcsafe.} = fail()

method letVisit*(market: JobMarket; id: ManagerId; team: ClubId) {.base, gcsafe.} =
  ## Let a manager look at a team as if it were his, until `endVisit`.
  fail()

method endVisit*(market: JobMarket) {.base, gcsafe.} =
  ## Put the manager who looked at another team back, if there is one.
  fail()

method wouldJoin*(market: JobMarket; invitation: Invitation): bool {.base, gcsafe.} =
  ## Would a player go to a club?
  fail()

method bringAlong*(market: JobMarket; player: PlayerId; club: ClubId) {.base, gcsafe.} =
  ## Let a new manager who still plays come to his club as a player too.
  fail()

method release*(market: JobMarket; player: PlayerId) {.base, gcsafe.} =
  ## Let a player look for another club.
  fail()

method changeMorale*(market: JobMarket; player: PlayerId; by: int) {.base, gcsafe.} = fail()

method stopGoingOn*(market: JobMarket) {.base, gcsafe.} =
  ## The days go by only when the player says so.
  fail()
