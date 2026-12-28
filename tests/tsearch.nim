## What the search for players does that is not the same in the original, or cannot be compared.

import std/[deques, options, sequtils]
import host/hosted_world
import play/days/everybody
import play/transfers/[player_finder, scouting, search]
import original_saves/original_memory
import player, reader_display, states, suites
import ui/[bars, letters, page]
import ui/search as search_page
import world/worlds except Player
from search_walks import arsenal, fillShortlist, waitForPlayer

type Visitor = ref object of ReaderDisplay
  ## Somebody who takes a player off the shortlist while they look at the page of a club.
  world: World

const team = ClubId(arsenal)

proc readWorld(prepare: proc (memory: OriginalMemory)): World =
  let start = restore(matchDay)
  prepare(start.computer.memory)
  result = start.computer.readWorld
  start.close

proc scoutFor(display: ReaderDisplay; world: World): Scouting =
  Scouting(people: newPeople(world, display), last: LastSearch(), team: team)

proc countListed(page: Page): int =
  page.targets.countIt(it.number in firstClubTarget ..< firstClubTarget + playersPerPage)

method ask(visitor: Visitor; ignored: Option[int]): int =
  result = visitor.answers.popFirst
  if result != firstClubTarget: return
  let scouting = visitor.scoutFor(visitor.world)
  scouting.takeOffShortlist(visitor.world.game.clubs[team].shortlist[0].player.get)

proc visitClub(): seq[int] =
  ## How many players are listed before and after the page of a club.
  let world = readWorld(fillShortlist)
  let visitor = Visitor(lettering: newReader([]).lettering, world: world,
                        answers: [firstClubTarget, doneTarget].toDeque)
  visitor.searchPlayers(visitor.scoutFor(world), isShortlist = true, keepsWrongAges = false)
  visitor.seen.map(countListed)

suite "the search for players":
  test "asks about removing after another page too":
    # The original forgets it then, and opens the player's page.
    let world = readWorld(fillShortlist)
    let display = newReader([removeTarget, skillsTarget, doneTarget, firstPlayerTarget, noTarget,
                             doneTarget])
    display.searchPlayers(display.scoutFor(world), isShortlist = true, keepsWrongAges = false)
    check display.seen.anyIt(it.targets.mapIt(it.number) == @[yesTarget, noTarget])

  test "looks at the shortlist again after the page of a club":
    let counts = visitClub()
    check counts.len == 2 and counts[1] == counts[0] - 1

  test "finds the ages on the button":
    # The original's are wrong for most of them.
    let world = readWorld(waitForPlayer)
    let scouting = newReader([]).scoutFor(world)
    scouting.look
    for (age, youngest, oldest) in [(from15To19, 15, 19), (from15To24, 15, 24),
                                    (from20To29, 20, 29), (from25To29, 25, 29)]:
      var criteria = usualCriteria(anywhere)
      criteria.age = age
      var found = Search(team: team, criteria: criteria).find(scouting)
      let ages = found.list(0, found.len).mapIt(world.game.players[it].age(world.game.today.get))
      check ages.allIt(it in youngest .. oldest)
      check oldest in ages and youngest + 1 in ages
