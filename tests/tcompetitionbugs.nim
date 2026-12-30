## What the original gets wrong about competitions and new games, and the port does not.
##
## Needs nothing of the original.

import std/[options, sequtils]
import helpers/[displays, invented_worlds, lone_days, suites]
import play/doors
import play/competitions/[competitions_today, organizer]
import play/days/[everybody, football_year]
import sim/teams
import sim/competitions/[famous_competitions, friendlies, rounds]
import ui/[competition_info, display, lettering, list_pages, page]
import world/[bookkeeping, creation, worlds]

# --- Draws and tables ---
# Bugs of the original about competitions: they are gone, unless a player wants to keep them. There
# is no original behind these games.

const
  friendlyDays = [Date(year: 1997, month: 9, day: 6), Date(year: 1998, month: 3, day: 24)]
  mostDays = 90 ## until the first round of the cup that has a page
  leastTies = 2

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
  let year = newPeople(world, display).newWorldYear(newDoors())
  year.goOnAfterStart(isSavedGame = false)
  for day in 1 .. mostDays:
    if world.campaigns[world.game.famous[dutchCup]].ties.len >= leastTies: return
    year.playDay(world)

suite "the bugs of the original about competitions":
  test "let the wrong country be at home in a friendly match, and ask for the wrong place":
    let world = newInventedWorld()
    check world.countMistakes(mixesUpHosts = false) == (0, 0)
    let mistakes = world.countMistakes(mixesUpHosts = true)
    check mistakes.hosts > 0 and mistakes.answers > 0

  test "hide the draw of the Dutch Cup":
    let world = newInventedWorld({netherlands})
    let display = newQuietDisplay(readGameFonts().measure)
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

# --- Preparing a season ---
# What the original gets wrong when it prepares the competitions of a season, and the port does
# not. There is no original behind these games.

const
  (pauseBegins, pauseEnds) = (Date(year: 1997, month: 12, day: 20),
                              Date(year: 1998, month: 1, day: 8))
  clubs = 22 ## of the second division of France
  (win, draw) = (3, 1)

proc beginSeason(kept: set[Bug]; country = france): World =
  ## The first day of a season in a country.
  result = newInventedWorld({country})
  let organizer = result.newOrganizer(newQuietDisplay(readGameFonts().measure), newDoors(),
                                      kept)
  organizer.playToday

proc countMatches(world: World; first, last: Date): int =
  ## The matches of France's second division from one day to another.
  result = 0
  var date = first
  while date <= last:
    result += world.calendar.fixturesOn(date).countIt(
      it.competition == world.game.famous[frenchSecond])
    date = date.dayAfter

suite "the plans for a season":
  test "leave the second division of France a break in winter":
    let (now, before) = (beginSeason({}), beginSeason({noFrenchBreak}))
    for world in [now, before]:
      let today = world.game.today.get
      check world.countMatches(today, today.daysLater(365)) == clubs * (clubs - 1)
    check now.countMatches(pauseBegins, pauseEnds) == 0
    check before.countMatches(pauseBegins, pauseEnds) > 0

  test "send four clubs down from the second divisions of Germany and Spain":
    for (country, division) in {germany: germanSecond, spain: spanishSecond}:
      for (kept, clubsDown) in {set[Bug]({}): 4, {fewRelegated}: 1}:
        let world = beginSeason(kept, country)
        let id = world.game.famous[division]
        check world.campaigns[id].tables[0].goDown == clubsDown
        let below = world.game.competitions[id].divisionBelow
        check toSeq(world.game.clubs.ids).countIt(
          world.game.clubs[it].division == some(below)) >= clubsDown # who take their places

  test "have matches on New Year's Day":
    const newYear = Date(year: 1998, month: 1, day: 1) # a Thursday
    for (kept, isPlayed) in {set[Bug]({}): true, {noNewYearsDay}: false}:
      check (beginSeason(kept, england).calendar.fixturesOn(newYear).len > 0) == isPlayed

  test "begin with the points that the Czech Republic has won":
    for (kept, points) in {set[Bug]({}): win + draw, {extraCzechPoints}: 2 * win + draw}:
      let world = beginSeason(kept)
      let group = world.campaigns[world.game.famous[worldCupQualifiers]].tables[5]
      let line = group.lines.filterIt(
        world.game.clubs[it.club].englishShortName == "Czech Republic")[0]
      check line.points == points

# --- New games ---
# What the original does wrongly when it creates a game, and the port does not.

const
  lastYear = 1996 ## of a career before the game
  mostNew = 0.3 ## of all managers

func countNewManagers(game: Game): int =
  ## Of clubs, not of countries.
  result = 0
  for club in game.clubs.items:
    if not club.isNational and club.matchesToProve > 0: inc result

func countPasts(world: World): int =
  ## How many players with only one name have a past?
  result = 0
  for id, player in world.game.players:
    if player.firstName == "" and world.playerAnnals[id].career.len > 0: inc result

func winnerOf(world: World; name: string; year: int): string =
  ## Who won a competition in a year.
  for id, competition in world.game.competitions:
    if competition.name != name: continue
    for final in world.campaigns[id].finals:
      if final.year == year: return world.game.clubs[final.winner.get].englishLongName
  ""

func hasRightYears(world: World): bool =
  ## Does every career end in the last season before the game, with one season for each year?
  for annals in world.playerAnnals.items:
    for i, season in annals.career:
      if season.year != lastYear - i: return false
  world.playerAnnals.items.anyIt(it.career.len > 0)

suite "bugs of a new game":
  test "are fixed for those with only one name, and for clubs with nearly the same one":
    const (cup, year) = ("Taça de Portugal", 1995)
    let world = newInventedWorld({spain, portugal})
    check world.countPasts > 0
    check newInventedWorld({spain, portugal}, kept = {lostCareers}).countPasts == 0
    check world.winnerOf(cup, year) == "Sporting Lisbon"
    let before = newInventedWorld({spain, portugal}, kept = {mixedUpClubs})
    check before.winnerOf(cup, year) == "Sporting Lanterns"

  test "are fixed for the dates of managers and the years of players":
    let world = newInventedWorld({italy})
    let count = world.game.countNewManagers
    check count > 0 and float(count) < mostNew * float(world.game.managers.len)
    check newInventedWorld({italy}, kept = {mixedUpStartDates}).game.countNewManagers == 0
    check world.hasRightYears
    check not newInventedWorld({italy}, kept = {wrongCareerYears}).hasRightYears
