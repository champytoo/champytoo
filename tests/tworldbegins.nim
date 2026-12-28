## The first days of a game that a world has created itself. Nothing was played yet, so much is
## empty that is not so in a snapshot.

import std/options
import host/original_fonts
import mode/[competition_office, football_year]
import offices/[doors, own_competition_office, own_people, own_season_end, own_year_office]
import io/game_files
import sim/[new_managers, retirement, teams]
import ui/game_fonts
import world/[creation, jobs, soundness]
import quiet_display, suites
from player import gameFolder

const
  days = 20
  endsOfLeagues = {belgiansFinish, dutchFinish, spaniardsFinish}
  leaguesOfGames = [{england}, {scotland, germany, france}, {italy, spain, netherlands},
                    {belgium, portugal}]

func findTeam(game: Game): ClubId =
  ## The first club of the first league. Nobody has entered a competition yet.
  let division = game.leagues[game.listPlayed[0]].divisions[0]
  for id, club in game.clubs:
    if club.division == some(division): return id
  raise newException(KeyError, "there is no such club")

proc begin(leagues: set[Country]): OwnPeople =
  ## A new game in which a person leads the first team of the first league.
  let world = create(NewWorld(leagues: leagues, random: Random(state: 1997),
                              readOfficial: openOfficial(gameFolder)))
  let lettering = openGameFiles(gameFolder).readOriginalFonts.measure
  result = newPeople(world, newQuietDisplay(lettering, isRead = true))
  let news = News()
  let team = world.game.findTeam
  world.join(team, world.game.newManager(team, "Ada", "Lovelace"), news)
  news.show(result.display)

proc beginYears(people: OwnPeople): OwnYearOffice =
  ## The money from competitions belongs to their matches, which are not played yet.
  people.newYearOffice(newDoors(refuse = proc (what: string) = discard))

proc perform(office: OwnYearOffice; people: OwnPeople; step: DayStep): bool {.discardable.} =
  ## Do a step if anybody does it yet, and see whether the world still hangs together.
  try: office.perform(step)
  except UnfinishedStep: return false
  let fault = people.world.findFault
  doAssert fault == "", "after " & $step & " on " & $people.world.game.today.get & fault
  true

proc playDays(leagues: set[Country]) =
  ## Play what there is of the first days, in the usual order.
  let people = begin(leagues)
  let office = people.beginYears
  office.goOnAfterStart(isSavedGame = false)
  var played = 0
  doAssert people.world.game.hasLeader
  while played < days:
    let step = office.nextStep.get
    office.perform(people, step)
    if step == talksGoOn: inc played # the last one that every day has
    office.goOn(step)

proc playEverything(leagues: set[Country]) =
  ## Do every step on the first day, also those of other days. Only the end of a league needs its
  ## whole table.
  let people = begin(leagues)
  let office = people.beginYears
  for step in DayStep:
    if step notin endsOfLeagues: office.perform(people, step)

proc comeAndGo(people: OwnPeople; count: int) =
  ## So many people lead the first team after each other, and stop playing.
  let (world, news) = (people.world, News())
  let team = world.game.findTeam
  for number in 1 .. count:
    let before = world.game.clubs[team].manager.get
    world.join(team, world.game.newManager(team, "Charles", "Babbage"), news)
    let person = world.game.managers[before].human.get
    world.game.retire(before)
    world.removePerson(person)
    let fault = world.findFault
    doAssert fault == "", "after " & $number & fault

func findRival(game: Game): ManagerId =
  ## A manager whose club has another one: the database has two.
  for id, manager in game.managers:
    if manager.club.isSome and game.clubs[manager.club.get].manager != some(id): return id
  raise newException(KeyError, "every manager has a club of his own")

proc letRivalRetire(mistakes: set[YearMistake]; isVacant: bool): tuple[isGone, isInCharge: bool] =
  ## Nobody else retires at the end of this season. Is he gone then, and is the one who has the job
  ## still there?
  let world = begin({england}).world
  template game: untyped = world.game
  let rival = game.findRival
  let club = game.managers[rival].club.get
  if isVacant: world.dismiss(club)
  let before = game.clubs[club].manager
  for id, manager in game.managers.items.mpairs:
    manager.yearsInGame = if ManagerId(id) == rival: 99 else: 0
  game.seasonsBegun = 2
  let display = newQuietDisplay(openGameFiles(gameFolder).readOriginalFonts.measure, isRead = true)
  newPeople(world, display, mistakes).endSeason
  (game.managers[rival].club != some(club), game.clubs[club].manager == before)

suite "a game that a world has created":
  for leagues in leaguesOfGames:
    test "goes through its first days with " & $leagues: playDays(leagues)
  test "can do every step on its first day":
    for leagues in leaguesOfGames: playEverything(leagues)
  test "has clubs with two managers, of whom one can retire without the other":
    check letRivalRetire({}, isVacant = false) == (true, true)
    check letRivalRetire({}, isVacant = true) == (true, true)
    check letRivalRetire({mistakenRetirement}, isVacant = false) == (true, false)
    check letRivalRetire({mistakenRetirement}, isVacant = true) == (true, true)
  test "keeps the winners of all years":
    const count = 40
    let people = begin({england})
    let office = newCompetitionOffice(people.world, people.display, newDoors())
    let cup = people.world.game.famous[faCup]
    let before = people.world.campaigns[cup].finals
    for number in 1 .. count:
      office.keepHistory(cup, ClubId(number), ClubId(0), hasFinal = true, isShared = false)
    let finals = people.world.campaigns[cup].finals
    check finals.len == before.len + count
    check finals[0].winner == some(ClubId(count))
    check finals[^1] == before[^1]
  test "has room for all who come and go over the years":
    const count = 40
    let people = begin({england})
    let before = people.world.game.managers.len
    people.comeAndGo(count)
    check people.world.game.managers.len == before + count
    check people.world.game.humans.len == 1
    let office = people.beginYears
    office.goOnAfterStart(isSavedGame = false)
    while people.world.game.daysPlayed < days:
      let step = office.nextStep.get
      office.perform(people, step)
      office.goOn(step)
