## Two months of a game whose clubs and people are made up: first nobody plays, then somebody leads
## a team.
##
## Needs nothing of the original.

import std/[options, sequtils, strutils]
import io/[game_files, official_files]
import mode/football_year
import offices/[doors, own_people, own_year_office]
import sim/[european_cups, manager_tables]
import ui/[bars, game_fonts, letters, main_menu, squad, start_menu]
import world/[creation, soundness]
import invented_files, own_games, own_leaders, quiet_display, roaming, suites
from folders import newFolder

const
  days = 60
  (englishLeague, slot, someClub, first) = (0, 1, 1, 0) ## places in lists
  clicks = [startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yesTarget,
            doneTarget]
  names = ["", "Ada", "Lovelace"]
  visits = @[ord(squadsItem), first, nameTarget, doneTarget, ord(generalButton), doneTarget,
             ord(fixturesButton), doneTarget, doneTarget, doneTarget]
  matches = 3
  leastSeats = 50000 ## of the ground of a final
  clicksOfWalk = 30
  leaguesOfWalks = [@[0, 1, 8], @[2, 3, 4], @[5, 6, 7]] ## by their places in the list

proc beginYear(world: World): OwnYearOffice =
  ## The days of a world in which nobody plays.
  let display = newQuietDisplay(openGameFiles(inventedFolder).readGameFonts.measure)
  let doors = newDoors()
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard
  result = newPeople(world, display).newYearOffice(doors)
  result.goOnAfterStart(isSavedGame = false)

proc playDay(office: OwnYearOffice; world: World) =
  ## Do all steps until the page of the calendar is turned.
  let day = world.game.today
  while world.game.today == day:
    let step = office.nextStep.get
    try: office.perform(step)
    except UnfinishedStep: discard # menus and saves
    office.goOn(step)

proc hasPlayed(clicker: Clicker; world: World): bool =
  let team = world.findLed
  clicker.isAtMenu and team.isSome and world.ownMatches(team.get) >= matches

suite "an invented game":
  test "goes on for two months, and every day hangs together":
    let world = create(NewWorld(leagues: {england}, random: Random(state: 1997),
                                readOfficial: openOfficial(inventedFolder)))
    check world.findFault == ""
    let office = world.beginYear
    for _ in 1 .. days:
      office.playDay(world)
      let fault = world.findFault
      doAssert fault == "", "on " & $world.game.today.get & fault
    let league = world.campaigns[world.game.famous[englishPremier]].tables[0]
    check league.lines.len == 20
    check league.lines.allIt(it.played > 3)

  test "says what it misses if there is no ground for a European final":
    let world = create(NewWorld(leagues: {england}, random: Random(state: 1997),
                                readOfficial: openOfficial(inventedFolder)))
    var random = Random(state: 1)
    let host = world.game.chooseHost([], leastSeats, random)
    check world.game.clubs[host].capacity >= leastSeats
    for club in world.game.clubs.items.mitems: club.capacity = min(club.capacity, leastSeats - 1)
    try:
      discard world.game.chooseHost([], leastSeats, random)
      check false
    except ValueError as error: check "no ground for a European final" in error.msg

  test "is played by somebody who looks around and leads a team in its matches":
    let game = newFolder().playLeading(names, clicks, hasPlayed, visits, inventedFolder)
    let club = game.world.game.clubs[game.world.findLed.get].longName
    for page in [club & " Squad", club & " Info", club & " Fixtures", "Full Time"]:
      check game.clicker.findPages(page).len > 0
    check game.world.findFault == ""

  test "lets somebody click anything, whatever leagues there are":
    for seed, leagues in leaguesOfWalks:
      let walk = roam(seed, clicksOfWalk, leagues, gameFolder = inventedFolder)
      check walk.world.findFault == ""
