## What the original does wrongly about boards, and the port does not. There is no original behind
## these games.

import std/options
import io/[game_files, official_files]
import offices/[own_jobs, own_people]
import sim/[boards, cup_outcomes]
import ui/game_fonts
import world/[creation, saved_games]
import quiet_display, suites
from player import gameFolder

const
  arsenal = ClubId(592)
  matchesLeft = 125 ## to prove himself, for a manager who then wins another cup
  someDays = 50 ## A board that wants another manager parts with him on one of seven.

proc newWorld(): World =
  create(NewWorld(leagues: {england}, random: Random(state: 1997),
                  readOfficial: openOfficial(gameFolder)))

proc praise(club: var Club; confidence, trust: int) =
  (club.confidence, club.pastConfidence, club.trust) = (confidence, 0, trust)

proc findSecurityAfterCup(overflows: bool): int =
  ## How safe is the job of a manager who has won almost too much, and then a cup?
  let world = newWorld()
  template club: untyped = world.game.clubs[arsenal]
  club.matchesToProve = matchesLeft
  var random = Random(state: 1)
  discard world.game.winCup(arsenal, world.game.famous[faCup], random)
  club.praise(confidence = 7345, trust = 8250)
  world.game.security(arsenal, overflows)

proc keepsManager(mistakes: set[YearMistake]): bool =
  ## Does Spain keep the manager with whom it has won for two years?
  let world = newWorld()
  let spain = world.game.leagues[spain].nations[0]
  template country: untyped = world.game.clubs[spain]
  country.matchesToProve = 26
  country.monthsInCharge = 37
  country.praise(confidence = 4289, trust = 10000)
  world.game.today = some(Date(year: 1999, month: 8, day: 1))
  let people = newPeople(world, newQuietDisplay(openGameFiles(gameFolder).readGameFonts.measure),
                         mistakes)
  let manager = country.manager
  for day in 1 .. someDays:
    inc world.game.daysPlayed
    people.letBoardsDecide
    if country.manager != manager: return false
  true

suite "matches in which a manager can prove himself":
  test "are counted however many they are":
    let world = newWorld()
    var random = Random(state: 1)
    template club: untyped = world.game.clubs[arsenal]
    club.matchesToProve = matchesLeft
    for cup in 1 .. 50: discard world.game.winCup(arsenal, world.game.famous[faCup], random)
    check club.matchesToProve > 256
    let reopened = readSavedGame(world.toSavedGame("many"))
    check reopened.game.clubs[arsenal].matchesToProve == club.matchesToProve

  test "are mended in a game that was saved with too little room for them":
    let world = newWorld()
    world.game.clubs[arsenal].matchesToProve = -126
    let reopened = readSavedGame(world.toSavedGame("too many"))
    check reopened.game.clubs[arsenal].matchesToProve == 130

suite "bugs of boards":
  test "are fixed: another cup does not make a job at a club less safe":
    check findSecurityAfterCup(overflows = false) > 7345
    check findSecurityAfterCup(overflows = true) < 7345

  test "are fixed: a country keeps the manager who has won most":
    check keepsManager({})
    check not keepsManager({overflowingTrust})
