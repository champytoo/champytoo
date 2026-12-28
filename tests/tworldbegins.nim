## The first days of a game that a world has created itself. Nothing was played yet, so much is
## empty that is not so in a snapshot.

import std/options
import mode/football_year
import offices/[doors, own_people, own_year_office]
import io/game_files
import sim/[new_managers, teams]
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
  let lettering = openGameFiles(gameFolder).readGameFonts.measure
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

suite "a game that a world has created":
  for leagues in leaguesOfGames:
    test "goes through its first days with " & $leagues: playDays(leagues)
  test "can do every step on its first day":
    for leagues in leaguesOfGames: playEverything(leagues)
