## More people in one game than the sixteen that the original had room for.
##
## Needs nothing of the original.

import std/[deques, options, sequtils]
import io/official_files
import play/managers/manager_choice
import sim/[games, random, teams]
import sim/managers/new_managers
import ui/[display, game_fonts, manager_choice, page]
import world/[creation, jobs, news, saved_games, soundness, worlds]
import differences, invented_files, suites

const people = peoplePerPage + 5

type Player = ref object of Display
  clicks: Deque[int]
  pages: seq[Page]

method show(display: Player; page: Page) = display.pages.add page

method ask(display: Player; ignored: Option[int]): int = display.clicks.popFirst

method isTold(display: Player; message: Message): bool = false

proc newWorld(): World =
  create(NewWorld(leagues: {england}, random: Random(state: 1997),
                  readOfficial: openOfficial(inventedFolder)))

proc letJoin(world: World; count: int) =
  ## Let so many people lead a club each.
  let clubs = toSeq(world.game.clubs.ids).filterIt(world.game.isReal(it) and
    not world.game.isNational(it) and world.game.clubs[it].manager.isSome)
  for i in 1 .. count:
    world.join(clubs[i], world.game.newManager(clubs[i], "Person", $i), News())

suite "many people in one game":
  test "are saved with it, and can leave again":
    let world = newWorld()
    world.letJoin(people)
    check world.game.humans.len == people
    check world.findFault == ""
    check findDifference(readSavedGame(world.toSavedGame("many"))[], world[]) == ""
    world.retire(world.game.humans[HumanId(3)].manager)
    check world.game.humans.len == people - 1
    check world.findFault == ""

  test "say who they are on more than one page":
    let world = newWorld()
    world.letJoin(people)
    let display = Player(lettering: readGameFonts().measure,
                         clicks: [nextPeople, nextPeople, 2].toDeque)
    let chosen = display.chooseManager(world.game)
    check chosen == some(world.game.humans[HumanId(peoplePerPage + 2)].manager)
    check display.pages[0].targets.countIt(it.number < peoplePerPage) == peoplePerPage
    check display.pages[^1].targets.countIt(it.number < peoplePerPage) == people - peoplePerPage

  test "can all look for a team, but not with the original's limit":
    let world = newWorld()
    world.letJoin(mostHumans)
    check world.game.requestVacantTeam(mostHumans + 1).newManager.isSome
    check world.game.requestVacantTeam(mostHumans + 1, mostHumans).newManager.isNone
