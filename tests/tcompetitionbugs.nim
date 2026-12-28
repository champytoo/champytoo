## Bugs of the original about competitions: they are gone, unless a player wants to keep them. There
## is no original behind these games.

import std/[options, sequtils]
import mode/football_year
import offices/[doors, own_people, own_year_office]
import sim/[famous_competitions, friendlies, national_friendlies, rounds]
import ui/[competition_info, display, draw_page, game_fonts, list_pages, page]
import world/[bookkeeping, creation]
import quiet_display, suites
import io/[game_files, official_files]
from player import gameFolder

const
  friendlyDays = [Date(year: 1997, month: 9, day: 6), Date(year: 1998, month: 3, day: 24)]
  mostDays = 90 ## until the first round of the cup that has a page
  leastTies = 2

proc newWorld(leagues: set[Country]): World =
  create(NewWorld(leagues: leagues, random: Random(state: 1997),
                  readOfficial: openOfficial(gameFolder)))

func rate(club: Club): int = (club.developed - 1) * 30 + club.standing
  ## By this it is decided who is at home.

proc countMistakes(world: World; mixesUpHosts: bool): tuple[hosts, answers: int] =
  ## How many countries would be at home against one that ranks as high as they do or higher?
  ## And how many opponents would not want to play where the match is?
  let friendlies = world.game.famous[internationalFriendlies]
  world.game.competitions[friendlies].rounds = friendlyDays.mapIt(
    CompetitionRound(date: some(it)))
  var random = Random(state: 7)
  result = (0, 0)
  for date in friendlyDays:
    for team in world.game.clubs.ids:
      if not world.game.hasFriendlies(team) or not world.game.isGoodEnough(team): continue
      let search = FriendlySearch(team: team, date: date)
      let offer = world.game.findOffer(search, world.fixturesOn, world.leagueDays, random,
                                       mixesUpHosts)
      if offer.isNone: continue
      let (opponent, isAtHome) = (offer.get.opponent, offer.get.isAtHome)
      if isAtHome and world.game.clubs[team].rate <= world.game.clubs[opponent].rate:
        inc result.hosts
      if not world.game.wantsFriendly(opponent, team, isAway = isAtHome, date, world.fixturesOn):
        inc result.answers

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
  test "let the wrong country be at home in a friendly match, and ask for the wrong place":
    let world = newWorld({england})
    check world.countMistakes(mixesUpHosts = false) == (0, 0)
    let mistakes = world.countMistakes(mixesUpHosts = true)
    check mistakes.hosts > 0 and mistakes.answers > 0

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
