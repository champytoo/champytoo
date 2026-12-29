## The end of a season for the clubs of a world: money from their owners, and more seats in their
## grounds.

import std/options
import ../../sim/teams
import ../../sim/clubs/[club_records, club_years]
import ../../ui/languages
import year_end

proc build(ending: YearEnd; id: ClubId) =
  ## Let a club enlarge its ground if it has to, which is the last that happens to it.
  if not ending.game.mayBuild(id): return
  let crowds = ending.world.clubAnnals[id].season.records.crowds
  let growth = ending.game.enlargeGround(id, crowds, ending.random)
  if growth.isSome and ending.game.isLedByHuman(id):
    ending.tell(describeGrowth(ending.game.clubs[id], id, growth.get))

proc endForClubs*(ending: YearEnd) =
  ## Go through all clubs.
  ending.showWork(tr"Updating Teams")
  for id in ending.game.clubs.ids:
    template club: untyped = ending.game.clubs[id]
    club.beginYear
    if ending.game.isNational(id): continue
    ending.game.supportReserves(id)
    let gift = ending.game.receiveGift(id, ending.random)
    if gift > 0 and ending.game.isLedByHuman(id): ending.tell(describeGift(club, id, gift))
    ending.build(id)
