## The end of a season for the clubs: money from their owners, and more seats in their grounds.

import std/options
import ../sim/[club_records, club_years, teams]
import ../ui/season_news
import season_end
export club_records, season_end

type YearPage* = enum
  ## What the board of a club has to say.
  aboutGift, aboutGround

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to do this")

method readCrowds*(ending: SeasonEnd; club: ClubId): Crowds {.base, gcsafe.} =
  ## Those of this season.
  fail()

method tell*(ending: SeasonEnd; club: ClubId; about: YearPage; page: Message) {.base, gcsafe.} =
  ## Show a page to the person who manages the club.
  fail()

proc goOnAfter*(ending: SeasonEnd; id: ClubId) =
  ending.showProgress(int(id), ending.game.clubs.len)

proc build*(ending: SeasonEnd; id: ClubId) =
  ## Let a club enlarge its ground if it has to, which is the last that happens to it.
  if ending.game.mayBuild(id):
    let growth = ending.game.enlargeGround(id, ending.readCrowds(id), ending.people.random)
    if growth.isSome:
      ending.store(id)
      if ending.game.isLedByHuman(id):
        ending.tell(id, aboutGround, describeGrowth(ending.game.clubs[id], id, growth.get))
  ending.goOnAfter(id)

proc beginYear(ending: SeasonEnd; id: ClubId) =
  ## All that a new year does to a club.
  template club: untyped = ending.game.clubs[id]
  club.beginYear
  if ending.game.isNational(id):
    ending.store(id)
    ending.goOnAfter(id)
    return
  ending.game.supportReserves(id)
  if club.reserves.isSome: ending.store(club.reserves.get)
  let gift = ending.game.receiveGift(id, ending.people.random)
  ending.store(id)
  if gift > 0 and ending.game.isLedByHuman(id):
    ending.tell(id, aboutGift, describeGift(club, id, gift))
  ending.build(id)

proc endForClubs*(ending: SeasonEnd; first = ClubId(0)) =
  ## Go through all clubs, from one of them on.
  for number in int(first) ..< ending.game.clubs.len:
    ending.beginYear(ClubId(number))
  ending.storeRandom
