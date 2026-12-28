## What the calendar is asked without showing anything, by the port's rules and by the original's:
## schedules of leagues, friendly matches, and what is on a day.

import std/[options, os, random, sequtils]
import host/[arranging_bridge, computer, fixtures_bridge, friendlies_bridge, processor,
             schedules_bridge, table_places]
import original_saves/[addresses, game_reader, original_memory]
import sim/[games, home_grounds, teams]
import fixture_pairs, pairs, states, suites

const
  answersAt = 0x4F00000'u32 ## where the original has nothing
  mostTeams = 24
  matchesToTake = 700 ## more than both halves of a season with all teams
  tables = 0 .. 63
  teamCountsAt = 0x15269A'u32.listed
  tableSize = 0x67B
  crowdSize = 20
  neighborlyCounts = [2, 3, 10, 19, 20]
  anything = -1
  lastMonth = 5
  questionCount = 400
  friendlyCount = 60
  months = ["1997-08", "1997-11", "1998-02", "1998-05"]
  hostAt = 0x17337C'u32.listed ## of the first competition
  competitionSize = 0x7D4
  groundsAt = 0x97F690'u32.listed
  clubsAt = 0x585260'u32.listed
  clubSize = 0x5BA
  cancelledAt = 0xD9
  mostCancelled = 10
  yearAt = 0xA4496F'u32.listed
  hosts = ["Germany", "England", "Netherlands", "Scotland"]

proc note(notes: var seq[Note]; what: string; answer: int) =
  notes.add Note(what: what, result: $answer)

proc ask(computer: Computer; listing: Address; registers: openArray[(Register, int)];
         stack: varargs[int]): int =
  ## The short number that a routine returns.
  int(cast[int16](computer.call(listing, registers, stack) and 0xFFFF))

proc takeMatches(computer: Computer): seq[Note] =
  ## The schedule for each number of teams, and then again from the start.
  result = @[]
  for teams in 2 .. mostTeams:
    computer.call(beginAt, {eax: teams})
    var matches = ""
    for i in 1 .. min(matchesToTake, 2 * teams * teams):
      computer.call(nextMatchAt, {eax: int(answersAt), edx: int(answersAt) + 1})
      matches.add computer.memory.readBytes(answersAt, 2)
    result.add Note(what: $teams & " teams", result: matches)

proc setTable(memory: OriginalMemory; table: int; teams: seq[ClubId]) =
  ## A table of these teams.
  memory.write(teamCountsAt + uint32(table * tableSize), uint8(teams.len))
  memory.writeTeams(table, teams)

proc pickNeighbors(random: var Rand; game: Game; count: int): seq[ClubId] =
  ## Teams of which most have another one from the same place next to them.
  while result.len < count:
    let id = ClubId(random.rand(game.clubs.len - 1))
    if not game.isReal(id) or id in result: continue
    for other in game.clubs.ids:
      if other != id and other notin result and game.isReal(other) and game.isNeighbour(id, other):
        result.add [id, other]
        break
  result.setLen(count)

proc keepApart(computer: Computer): seq[Note] =
  ## The tables of all leagues, and then some with many teams of one country in the first table,
  ## and with nobody but neighbours.
  let game = computer.memory.readGame
  for table in tables:
    let teams = computer.memory.readTeams(table)
    if teams.len > 0 and teams.deduplicate.len == teams.len: # and not empty places of a cup
      computer.call(beginAt, {eax: teams.len})
      computer.call(keepApartAt, {eax: 0, edx: table})
  var random = initRand(5)
  result = @[]
  for count in neighborlyCounts:
    for attempt in 1 .. crowdSize:
      let nation = game.clubs[ClubId(random.rand(game.clubs.len - 1))].nation
      var teams: seq[ClubId]
      while teams.len < count:
        let id = ClubId(random.rand(game.clubs.len - 1))
        if game.isReal(id) and id notin teams and
            (game.clubs[id].nation == nation or random.rand(400) == 0): teams.add id
      if attempt mod 4 == 0: teams = random.pickNeighbors(game, count)
      computer.memory.setTable(0, teams)
      computer.call(beginAt, {eax: count})
      computer.call(keepApartAt, {eax: 0, edx: 0})
      result.add Note(what: $teams, result: $computer.memory.readTeams(0))

proc pickDay(random: var Rand; game: Game): Date =
  ## From today on, but not in the last weeks, for which the original has wrong weekdays.
  let today = game.today.get
  result = today.daysLater(random.rand(200))
  if result.year > game.season and result.month > lastMonth: result = today.dayAfter

proc pickTeam(random: var Rand; game: Game; isNational: bool): ClubId =
  while true:
    result = ClubId(random.rand(game.clubs.len - 1))
    if game.isReal(result) and game.isNational(result) == isNational: return

func hasCompetition(game: Game; team, opponent: ClubId): bool =
  ## Do friendly matches of these teams belong to a competition? For two clubs of a country whose
  ## leagues are not played, the original takes any number that it finds. Nobody asks for that.
  game.isNational(team) or game.isPlayed(team) or
    game.clubs[team].nation != game.clubs[opponent].nation

proc askForInternationalDays(computer: Computer): seq[Note] =
  ## Whether each country has time for a friendly match on the days that are meant for them.
  let game = computer.memory.readGame
  result = @[]
  for round in game.competitions[game.famous[internationalFriendlies]].rounds:
    if round.date.isNone: continue
    let date = round.date.get
    for team in game.clubs.ids:
      if not game.isNational(team): continue
      let day = {eax: date.day, edx: date.month, ebx: date.year - 1900, ecx: int(team)}
      result.note "can " & $team & " " & $date, ord((computer.ask(canPlayAt, day) and 0xFF) != 0)

proc askAboutFriendlies(computer: Computer): seq[Note] =
  ## Whether teams can and want to play, and some matches, which then are in the way of others.
  let game = computer.memory.readGame
  let first = CompetitionId(0)
  var random = initRand(7)
  var favorites: array[bool, seq[ClubId]]
  for isNational, teams in favorites.mpairs:
    for i in 1 .. crowdSize: teams.add random.pickTeam(game, isNational)
  for id, club in game.clubs:
    if club.isUnder21 and game.isPlayed(id): favorites[true].add id
    if club.division == some(first) and favorites[false].len < 2 * crowdSize:
      favorites[false].add id
  for teams in favorites:
    for team in teams: # some have called off matches
      computer.memory.write(clubsAt + uint32(int(team) * clubSize) + cancelledAt,
                            uint8(random.rand(mostCancelled)))
  result = @[]
  for i in 1 .. questionCount:
    let teams = favorites[random.rand(3) == 0]
    let (team, opponent) = (random.sample(teams), random.sample(teams))
    let date = random.pickDay(game)
    let day = {eax: date.day, edx: date.month, ebx: date.year - 1900, ecx: int(team)}
    let what = $team & " " & $opponent & " " & $date
    result.note "can " & what, ord((computer.ask(canPlayAt, day) and 0xFF) != 0)
    let isAway = random.rand(1)
    if team != opponent:
      result.note "wants " & what & " " & $isAway,
                  ord((computer.ask(wantsAt, day, int(opponent), isAway) and 0xFF) != 0)
    if i mod (questionCount div friendlyCount) == 0 and team != opponent and
        game.hasCompetition(team, opponent):
      computer.call(arrangeFriendlyAt, day, int(opponent))

proc askAboutDays(computer: Computer): seq[Note] =
  ## Which match is on a day and how the first leg ended.
  let game = computer.memory.readGame
  var random = initRand(11)
  proc maybe(number: int): int = (if random.rand(2) == 0: number else: anything)
  var date = Date(day: 16, month: 7, year: game.season)
  result = @[]
  for number in 1 .. 364:
    let day = {eax: date.day, edx: date.month}
    result.note "count " & $date, computer.ask(countOnDayAt, day)
    for attempt in 1 .. 4:
      let team = maybe(int(random.pickTeam(game, random.rand(1) == 0)))
      let stack = [maybe(random.rand(1)), maybe(random.rand(1)), maybe(random.rand(23)),
                   maybe(random.rand(8))]
      let national = maybe(random.rand(1))
      result.note "on " & $date & " " & $team & " " & $national & " " & $stack,
                  computer.ask(findOnDayAt, {eax: date.day, edx: date.month, ebx: team,
                                             ecx: national}, stack)
    date = date.dayAfter

proc askForFirstLegs(computer: Computer): seq[Note] =
  let game = computer.memory.readGame
  result = @[]
  for id, competition in game.competitions:
    for number, round in competition.rounds:
      for team, club in game.clubs:
        if club.division.isNone or int(team) mod 7 != 0: continue
        computer.memory.writeBytes(answersAt, "\0\0")
        computer.call(readFirstLegAt, {eax: int(id), edx: number, ebx: int(team), ecx: anything},
                      int(answersAt), int(answersAt) + 1)
        result.add Note(what: $id & " " & $number & " " & $team,
                        result: computer.memory.readBytes(answersAt, 2))

proc chooseGrounds(computer: Computer): seq[Note] =
  ## For the World Cup in France, and for all competitions in other countries some years later.
  let game = computer.memory.readGame
  computer.call(chooseHostGroundsAt, {eax: int(game.famous[worldCup])})
  result.add Note(what: "France", result: computer.memory.readBytes(groundsAt, 20))
  computer.memory.write(yearAt, 101'u8)
  for name in hosts:
    for id, club in game.clubs:
      if club.englishShortName != name: continue
      for cup in [worldCup, europeanChampionship]:
        let place = hostAt + uint32(int(game.famous[cup]) * competitionSize)
        computer.memory.write(place, int16(id))
        computer.call(chooseHostGroundsAt, {eax: int(game.famous[cup])})
        result.add Note(what: name & " " & $cup, result: computer.memory.readBytes(groundsAt, 20))

suite "the calendar":
  test "has the original's schedules for any number of teams":
    let pair = newFixturePair(mainMenu.makePath)
    pair.doBoth(takeMatches)
    pair.doBoth(keepApart)
    pair.compareEverything

  test "has the grounds of great competitions of countries":
    let pair = newFixturePair(mainMenu.makePath)
    pair.doBoth(chooseGrounds)
    pair.compareEverything

  for month in months:
    test "knows what is on each day and which friendly matches can be from " & month:
      if fileExists(seasonFolder / month):
        let pair = newFixturePair(seasonFolder / month)
        pair.doBoth(askAboutDays)
        pair.doBoth(askForFirstLegs)
        pair.doBoth(askForInternationalDays)
        pair.doBoth(askAboutFriendlies)
        pair.compareEverything
      else: skip()
