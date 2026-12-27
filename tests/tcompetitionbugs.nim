## Bugs of the original about competitions: they are gone, unless a player wants to keep them. There
## is no original behind these games.

import std/[options, sequtils]
import mode/football_year
import offices/[doors, own_people, own_year_office]
import sim/famous_competitions
import ui/[competition_info, display, draw_page, game_fonts, list_pages, page]
import world/creation
import quiet_display, suites
import io/[game_files, official_files]
from player import gameFolder

const
  mostDays = 90 ## until the first round of the cup that has a page
  leastTies = 2

proc newWorld(leagues: set[Country]): World =
  create(NewWorld(leagues: leagues, random: Random(state: 1997),
                  readOfficial: openOfficial(gameFolder)))

proc playToDutchCup(world: World; display: Display) =
  ## Let days go by until teams have been drawn for the cup.
  let office = newPeople(world, display).newYearOffice(newDoors())
  office.goOnAfterStart(isSavedGame = false)
  for day in 1 .. mostDays:
    if world.campaigns[world.game.famous[dutchCup]].ties.len >= leastTies: return
    let today = world.game.today
    while world.game.today == today:
      let step = office.nextStep.get
      try: office.perform(step)
      except UnfinishedStep: discard # menus and saves
      office.goOn(step)

suite "the bugs of the original about competitions":
  test "hide the draw of the Dutch Cup":
    let world = newWorld({netherlands})
    let display = newQuietDisplay(openGameFiles(gameFolder).readGameFonts.measure)
    world.playToDutchCup(display)
    let cup = world.game.famous[dutchCup]
    let teams = 2 * world.campaigns[cup].ties.len
    proc offersDraw(forgetsDutch: bool): bool =
      let page = competitionPage(display.lettering, world.game, cup, Photo(), teams, forgetsDutch)
      page.targets.anyIt(it.number == ord(wholeDraw))
    check offersDraw(forgetsDutch = false)
    check not offersDraw(forgetsDutch = true)
    display.show(drawPage(display.lettering, world.game, cup, world.campaigns[cup].ties,
                          Pages(shown: 1, count: 1)))
