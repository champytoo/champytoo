## Games that begin in another season than 1997, as a database for it wants.

import std/[options, os, sequtils]
import helpers/[folders, invented_worlds, suites]
import io/[game_files, official_databases]
import play/everybody
import play/days/football_year
import sim/[random, teams]
import sim/countries/tournaments
import sim/start/entries
import world/soundness

const later = DatabaseSeason(first: 2026, inFiles: 1997)

proc filesFor(season: DatabaseSeason): ReadOfficial =
  ## Those of the invented game, for another season.
  let files = openOfficial(inventedFolder)
  result = proc (name: string): string {.gcsafe.} =
    if name == seasonFile: season.toSeasonFile else: files(name)

proc newWorldFor(season: DatabaseSeason): World =
  create(NewWorld(leagues: {england}, random: Random(state: 1997), readOfficial: season.filesFor))

proc playSeason(world: World) =
  ## Until the next one has begun.
  let (year, last) = (world.newYear, world.game.season)
  year.goOnAfterStart(isSavedGame = false)
  year.playUntil(proc (step: DayStep): bool = world.game.season != last)

suite "the season of a database":
  test "is that of 1997 if no file says anything else that is possible":
    for text in ["", "2026", "2026 1997 1", "soon 1997", "1066 1997", "2026 9999"]:
      let folder = newFolder()
      writeFile(folder / seasonFile, text)
      check openOfficial(folder).readSeason == usualSeason
    check openOfficial(newFolder()).readSeason == usualSeason
    check later.filesFor.readSeason == later

  test "makes real years of those in the files":
    let moved = DatabaseSeason(first: 2026, inFiles: 2002)
    check "21.7.76".toDate(moved) == some(Date(year: 2000, month: 7, day: 21))
    check "21.7.86".toDate(moved).get.year == 2010
    check "21.7.87".toDate(moved).isNone # as nobody is that young
    check "6.99".toMonth(moved) == some(Month(year: 2023, month: 6))
    check "6.07".toMonth(moved) == some(Month(year: 2031, month: 6))
    let real = DatabaseSeason(first: 2024, inFiles: 2024)
    check "21.7.07".toDate(real).get.year == 2007
    check "21.7.85".toDate(real).get.year == 1985
    check "6.25".toMonth(real).get.year == 2025

  test "leaves the years of 1997/98 as the original reads them":
    check "1.1.81".toDate.get.year == 1981
    check "1.1.82".toDate.isNone
    check ("6.09".toMonth.get.year, "6.10".toMonth.get.year) == (2009, 1910)

suite "a game that begins in 2026":
  let (world, usual) = (later.newWorldFor, usualSeason.newWorldFor)

  test "has a first day in that year, and everybody is as old as in 1997":
    check world.game.today == some(Date(year: 2026, month: 7, day: 16))
    check world.game.weekday == thursday
    check (world.game.season, world.game.firstSeason) == (2026, 2026)
    proc ages(world: World): seq[int] =
      world.game.players.items.toSeq.filterIt(it.born.day > 0)
        .mapIt(it.born.yearsUntil(world.game.today.get))
    check world.ages.max < 60 and world.ages.min >= 15
    check abs(world.ages.foldl(a + b) div world.ages.len -
              usual.ages.foldl(a + b) div usual.ages.len) <= 1

  test "knows nothing that was only true in 1997":
    let champions = world.campaigns[world.game.famous[championsLeague]].finals
    check champions[0].year == 2026
    check champions[1].year == 1997
    check usual.campaigns[usual.game.famous[championsLeague]].finals[0].year == 1997
    check world.game.dearestTransfer.date.isNone

suite "a game that begins in 1996":
  let world = DatabaseSeason(first: 1996, inFiles: 1996).newWorldFor

  test "has a first day in that year":
    check world.game.today == some(Date(year: 1996, month: 7, day: 16))
    check world.game.weekday == tuesday
    check world.findFault == ""

  test "knows who had won by then, and nothing that came later":
    for (name, year) in {championsLeague: 1996, worldClubCup: 1995, europeanChampionship: 1996,
                         worldCup: 1994}:
      check world.campaigns[world.game.famous[name]].finals[0].year == year
    let before = DatabaseSeason(first: 1995, inFiles: 1995).newWorldFor
    for (name, year) in {championsLeague: 1995, worldClubCup: 1994, europeanChampionship: 1992}:
      check before.campaigns[before.game.famous[name]].finals[0].year == year
    for (world, host) in {before: england, world: netherlands}:
      check world.game.competitions[world.game.famous[europeanChampionship]].host ==
        some(world.game.nationOf(host))

proc checkTournaments(first: int) =
  ## Play the first season of a game that begins in this year. A tournament ends it in every second.
  let world = DatabaseSeason(first: first, inFiles: min(first, 1997)).newWorldFor
  world.playSeason
  check world.findFault == ""
  for (tournament, season) in [(worldCup, withWorldCup),
                               (europeanChampionship, withEuropeanChampionship)]:
    let finals = world.campaigns[world.game.famous[tournament]].finals
    check (finals[0].year == first + 1) == (first.inFourYears == season)

suite "a first season before a World Cup":
  test "ends with it": checkTournaments(2025)

suite "a first season after a World Cup":
  test "has no tournament": checkTournaments(2026)

suite "a first season before a European Championship":
  test "ends with it": checkTournaments(2027)
  test "ends with that of 1996": checkTournaments(1995)

suite "a first season after a European Championship":
  test "has no tournament": checkTournaments(2028)
  test "has none in 1996 either": checkTournaments(1996)
