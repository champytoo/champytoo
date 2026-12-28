## What the search for players does that is not the same in the original, or cannot be compared.
##
## Needs nothing of the original.

import std/[deques, options, sequtils]
import play/days/everybody
import play/transfers/[player_finder, scouting, search]
import sim/transfers/deals
import invented_worlds, reader_display, suites
import ui/[bars, letters, page]
import ui/search as search_page

type Visitor = ref object of ReaderDisplay
  ## Somebody who takes a player off the shortlist while they look at the page of a club.
  world: World

const listedStep = 100 ## how far apart those on the shortlist are

func ownTeam(world: World): ClubId = world.clubsOf(englishPremier)[0]

proc newListWorld(): World =
  ## The first team has players from everywhere on its shortlist, one of them with an offer.
  result = newInventedWorld()
  let team = result.ownTeam
  result.letJoin(team)
  for i, place in result.game.clubs[team].shortlist.mpairs:
    place.player = some(PlayerId((i + 1) * listedStep))
  let bid = openBid(team, unlisted, result.game.today.get)
  result.deals.add Deal(player: PlayerId(listedStep), bids: @[bid])

proc scoutFor(display: ReaderDisplay; world: World): Scouting =
  Scouting(people: newPeople(world, display), last: LastSearch(), team: world.ownTeam)

proc countListed(page: Page): int =
  page.targets.countIt(it.number in firstClubTarget ..< firstClubTarget + playersPerPage)

method ask(visitor: Visitor; ignored: Option[int]): int =
  result = visitor.answers.popFirst
  if result != firstClubTarget: return
  let scouting = visitor.scoutFor(visitor.world)
  scouting.takeOffShortlist(visitor.world.game.clubs[visitor.world.ownTeam].shortlist[0].player.get)

proc visitClub(): seq[int] =
  ## How many players are listed before and after the page of a club.
  let world = newListWorld()
  let visitor = Visitor(lettering: newReader([]).lettering, world: world,
                        answers: [firstClubTarget, doneTarget].toDeque)
  visitor.searchPlayers(visitor.scoutFor(world), isShortlist = true, keepsWrongAges = false)
  visitor.seen.map(countListed)

suite "the search for players":
  test "asks about removing after another page too":
    # The original forgets it then, and opens the player's page.
    let world = newListWorld()
    let display = newReader([removeTarget, skillsTarget, doneTarget, firstPlayerTarget, noTarget,
                             doneTarget])
    display.searchPlayers(display.scoutFor(world), isShortlist = true, keepsWrongAges = false)
    check display.seen.anyIt(it.targets.mapIt(it.number) == @[yesTarget, noTarget])

  test "looks at the shortlist again after the page of a club":
    let counts = visitClub()
    check counts.len == 2 and counts[1] == counts[0] - 1

  test "finds the ages on the button":
    # The original's are wrong for most of them.
    let world = newListWorld()
    let scouting = newReader([]).scoutFor(world)
    scouting.look
    for (age, youngest, oldest) in [(from15To19, 15, 19), (from15To24, 15, 24),
                                    (from20To29, 20, 29), (from25To29, 25, 29)]:
      var criteria = usualCriteria(anywhere)
      criteria.age = age
      var found = Search(team: world.ownTeam, criteria: criteria).find(scouting)
      let ages = found.list(0, found.len).mapIt(world.game.players[it].age(world.game.today.get))
      check ages.allIt(it in youngest .. oldest)
      check oldest in ages and youngest + 1 in ages
