## Small questions that pages and rules ask all the time, against the original's answers.

import std/[options, os, random, sequtils, strutils]
import helpers/[original_alone, pairs, player, prepared_teams, states, suites]
import host/[addresses, computer, fixtures_bridge, live_competitions, live_game, live_market,
             page_display, processor]
import io/texts
import original_saves/original_memory
import sim/games
import sim/clubs/finances
import sim/competitions/fixtures
import sim/teams/squads
import sim/transfers/[deals, shortlists, worth]

# --- Questions ---
# Small questions that pages and rules ask all the time, and small things that they do, against the
# original's routines for them.

const
  (findCompetitions, isInRoundAt) = (0x33B48'u32, 0x321F0'u32)
  (listBidsAt, listSuitorsAt) = (0x86B14'u32, 0x7FEFC'u32)
  (fundsAt, chooseGroundAt) = (0x7B678'u32, 0x79834'u32)
  countSeasonAt = 0x65C80'u32
  (findShirtAt, takeShirtAt, leaveSquadAt) = (0x72834'u32, 0x72814'u32, 0x7AE80'u32)
  listPlace = textPlace + 0x40
  (groupsAt, currentRoundAt) = (0x4F'u32, 0x5CF'u32) ## in a competition
  everyCompetition = -1
  mostWanted = 700 ## players
  sentHomeAt = 0x121 ## of a nation: how many are to be called up in the place of others

proc lookAt(months: openArray[string]; look: proc (computer: Computer) {.nimcall, gcsafe.}) =
  ## Look at the game in some months of a season.
  for month in months: restoreFrom(findState(month)).inComputer(look)

proc lookAtCountries(month: string; look: proc (computer: Computer) {.nimcall, gcsafe.}) =
  ## The same in the seasons with three countries each that were recorded.
  for leagues in [{england, scotland, germany}, {france, italy, spain},
                  {netherlands, belgium, portugal}]:
    let path = seasonsFolder(leagues) / month
    if fileExists(path): restoreFrom(path).inComputer(look)

proc expect(isRight: bool; what: string) =
  if not isRight: raise newException(Mismatch, what)

proc listEntrants(memory: OriginalMemory; step: int): seq[ClubId] =
  ## Some of the teams that are in competitions.
  var entrants: seq[ClubId]
  for number in 0 ..< memory.countCompetitions:
    for team in memory.readEntrants(CompetitionId(number)):
      if team notin entrants: entrants.add team
  result = @[]
  for i in countup(0, entrants.high, step): result.add entrants[i]

proc enter(memory: OriginalMemory; team: ClubId; cup: CompetitionId; number: int) =
  ## Let a team be in a competition in one of the ways that there are.
  var draw = memory.readDraw(cup)
  let line = if draw.len > 0: number mod draw.len else: 0
  case number mod 7
  of 0: memory.writeEntrants(cup, memory.readEntrants(cup) & team)
  of 1:
    if memory.countGroups(cup) > 0: memory.writeTeams(memory.findTable(cup, group = 0), @[team])
  of 2 .. 5:
    if draw.len == 0: return
    let contender = if number mod 2 == 0: addr draw[line].home else: addr draw[line].away
    if number mod 7 < 4: contender.team = some(team) else: contender.other = some(team)
    memory.storeTies(cup, draw)
  else: discard

proc playForAnother(memory: OriginalMemory; team: ClubId; number: int) =
  ## Let some matches of a team be of another competition, which can be a part of one.
  let game = memory.readGame
  let season = FixtureSearch(club: some(team))
  func read(date: Date; club: Option[ClubId]): seq[Fixture] = memory.readFixtures(date, club)
  var parts: seq[CompetitionId]
  for competition in game.competitions.items:
    for part in competition.otherParts:
      if part.isSome: parts.add part.get
  for direction in SearchDirection:
    for i, match in season.listAll(game.today.get, direction, game, read):
      if (i + number) mod 4 != 0: continue
      var changed = match
      changed.competition = parts[(i + number) mod parts.len]
      memory.changeFixture(changed)

proc compareCompetitions(computer: Computer) =
  ## Ask for many teams, in other competitions each time.
  let memory = computer.memory
  let cups = memory.countCompetitions
  for i, team in memory.listEntrants(step = 9):
    for number in countup(i mod 5, cups - 1, 5):
      memory.enter(team, CompetitionId(number), i + number)
    memory.playForAnother(team, i)
    for withTable in [false, true]:
      let count = computer.call(findCompetitions, {eax: int(team), edx: int(listPlace),
                                                   ebx: ord(withTable)}) and 0xFF
      let expected = memory.readBytes(listPlace, int(count)).mapIt(CompetitionId(it))
      let found = computer.listCompetitions(team, withTable)
      expect found == expected, "team " & $team & ": " & $found & ", not " & $expected

proc compareRounds(computer: Computer) =
  ## Ask in each round of each competition, and of some also as if they had no groups.
  let memory = computer.memory
  for number in 0 ..< memory.countCompetitions:
    let cup = CompetitionId(number)
    for round in 0 .. memory.readCompetition(cup).rounds.high:
      memory.write(cup.placeOf.address + currentRoundAt, uint8(round))
      if round mod 4 == 1: memory.write(cup.placeOf.address + groupsAt, 0'u8)
      for i, team in memory.readEntrants(cup):
        if (i + round) mod 5 != 0: continue
        if i mod 3 == 0: memory.enter(team, cup, i + round)
        let answer = computer.call(isInRoundAt, {eax: number, edx: int(team)}) and 0xFF
        expect memory.isInRound(team, cup) == (answer != 0), $team & " in " & $cup

proc askForText(computer: Computer; listing: Address; player: PlayerId): string =
  computer.memory.readText(cast[Address](computer.call(listing, {eax: int(player)}))).decode

proc compareWishes(computer: Computer) =
  ## Who bids for the players that somebody wants, and who wants them.
  let memory = computer.memory
  var game = memory.readGame
  var deals = memory.readDeals
  for i, deal in deals.mpairs: # The clubs in the next deal want him too.
    if i mod 3 != 0 and deal.bids.len < mostBids: deal.bids.add deals[(i + 1) mod deals.len].bids[0]
  memory.writeDeals(deals)
  func name(clubs: seq[ClubId]): string = clubs.mapIt(game.clubs[it].englishShortName).join("/")
  var wanted: seq[PlayerId]
  for id in game.clubs.ids:
    template club: untyped = game.clubs[id]
    var isChanged = false
    for number, place in club.shortlist.mpairs:
      if (int(id) + number) mod 11 == 0: # so that some are wanted by many
        place.player = some(PlayerId((int(id) * 5 + number) mod mostWanted))
        isChanged = true
      if place.player.isSome and int(place.player.get) mod 7 == 0: wanted.add place.player.get
    if isChanged: memory.writeClub(id, club)
  for player in deduplicate(wanted & deals.mapIt(it.player)):
    expect deals.listBidders(player).name == computer.askForText(listBidsAt, player),
           "bids for " & $player
    expect game.listSuitors(player).name == computer.askForText(listSuitorsAt, player),
           "suitors of " & $player

proc compareGrounds(computer: Computer) =
  ## The photo and the funds of each club.
  let memory = computer.memory
  for number in 0 ..< memory.countClubs:
    let club = ClubId(number)
    let funds = computer.callForFraction(fundsAt, {eax: number})
    expect memory.readClub(club).countFunds == funds, "funds of " & $club
    if number mod 5 != 0 and memory.readClub(club).division.isNone: continue
    var photos: array[2, string]
    for i, photo in photos.mpairs:
      memory.write(photoStaysAt, uint8(ord(number mod 9 == 0)))
      memory.writeBytes(currentPhotoAt, "before.pcx\0")
      if i == 0: computer.call(chooseGroundAt, {eax: number})
      else: computer.chooseGround(club)
      photo = memory.readText(currentPhotoAt)
    expect photos[0] == photos[1], photos[1] & ", not " & photos[0]

proc doApart(month: string; original, ours: proc (computer: Computer) {.nimcall, gcsafe.}) =
  ## Let the original's routines and ChampyToo change the same game, and compare all memory.
  let pair = newPair(findState(month))
  pair.original.perform(proc () = original(pair.original.computer))
  pair.ours.perform(proc () = ours(pair.ours.computer))
  pair.compareEverything

iterator eachSeason(computer: Computer): (PlayerId, ClubId) =
  ## Some players with each of their clubs, while their career is in memory.
  let game = computer.memory.readGame
  for number in countup(0, game.players.len - 1, 41):
    if game.players[PlayerId(number)].club.isSome:
      for season in computer.readCareer(PlayerId(number)):
        if season.club.isSome: yield (PlayerId(number), season.club.get)

iterator eachNational(memory: OriginalMemory): (PlayerId, ClubId, bool) =
  ## Players of national squads who leave them, with their shirts or not.
  let game = memory.readGame
  for team, club in game.clubs:
    if club.continent.isNone and not club.isUnder21: continue
    for i in countup(0, club.squadSize - 1, 3):
      yield (club.squad[i].get, team, (int(team) + i) mod 4 != 0)

suite "small questions":
  test "find the competitions of a team":
    lookAt(["1997-08", "1998-01", "1998-05"], compareCompetitions)
    "1997-12".lookAtCountries(compareCompetitions)
  test "find who is still in a cup":
    lookAt(["1997-08", "1997-11", "1998-03", "1998-06"], compareRounds)
    "1998-05".lookAtCountries(compareRounds)
  test "find the clubs that want a player":
    lookAt(["1997-10", "1998-06"], compareWishes)
    "1997-12".lookAtCountries(compareWishes)
  test "find the photo and the funds of a club":
    lookAt(["1997-10"], compareGrounds)

suite "small changes":
  test "count the season of a player":
    for month in ["1997-12", "1998-05"]:
      month.doApart(
        original = proc (computer: Computer) =
          for player, club in computer.eachSeason:
            computer.call(countSeasonAt, {eax: int(player), edx: int(club),
                                          ebx: everyCompetition}),
        ours = proc (computer: Computer) =
          for player, club in computer.eachSeason: computer.memory.countSeason(player, club))

  test "take players out of national squads":
    for month in ["1997-10", "1998-06"]:
      month.doApart(
        original = proc (computer: Computer) =
          for player, team, takesShirt in computer.memory.eachNational:
            if takesShirt:
              let shirt = cast[int8](computer.call(findShirtAt, {
                eax: int(player), edx: int(team)}) and 0xFF)
              computer.call(takeShirtAt, {eax: int(team), edx: int(shirt)})
              computer.call(leaveSquadAt, {eax: int(player), edx: int(team)})
            let place = clubTable.start.listed + Address(int(team) * clubTable.size + sentHomeAt)
            computer.memory.write(place, computer.memory.read(place, uint8) + 1),
        ours = proc (computer: Computer) =
          for player, team, takesShirt in computer.memory.eachNational:
            var club = computer.memory.readClub(team)
            club.withdraw(player, takesShirt)
            computer.memory.writeClub(team, club))

# --- Questions about clubs ---
# Small questions about clubs that the original asks of ChampyToo, against its own answers.

const
  isOnHoliday = 0x18CDC2'u32.listed

suite "small questions about clubs":
  test "have the original's answers":
    var pair = newPair(severalManagers)
    pair.doBoth(proc (computer: Computer): seq[Note] =
      let memory = computer.memory
      memory.write(isOnHoliday, 1'u8) # the first of those who play
      let led = memory.listLedTeams(orOnHoliday = true).mapIt(int(it))
      for number, club in led[0 .. 1] & 7:
        for place in 0 .. 1:
          computer.call(noteFormAt, {eax: club, edx: place, ebx: 10 * place - 3 * number})
      result = @[]
      for kind in -1 .. 1:
        for orOnHoliday in 0 .. 1:
          for exception in [-1, led[0], led[1]]:
            let count = computer.call(countLedTeamsAt,
                                      {eax: kind, edx: exception, ebx: orOnHoliday})
            result.add Note(what: $(kind, orOnHoliday, exception), result: $count))
    pair.compareEverything

# --- How good players seem ---
# How good players seem to ChampyToo, against the original's answers.
# `tcontractbugs.nim` has what ChampyToo does better.

const
  days = [(20, 7), (15, 7), (16, 7), (3, 2), (30, 6), (1, 12)] ## with their months

proc varyPlayers(memory: OriginalMemory) =
  ## Every place and age, and anything that a player can be good at.
  var random = initRand(5)
  let game = memory.readGame
  for id, original in game.players:
    var player = original
    if random.rand(1) == 0:
      for fit in player.positions.mitems: fit = Fit(random.rand(2))
      for fit in player.sides.mitems: fit = Fit(random.rand(2))
    if random.rand(1) == 0:
      player.born = Date(day: random.rand(1 .. 28), month: random.rand(1 .. 12),
                         year: game.today.get.year - random.rand(16 .. 40))
    for attribute in Attribute:
      if random.rand(3) == 0: player.attributes[attribute] = random.rand(1 .. 20)
    for season in [addr player.domesticSeason, addr player.europeanSeason]:
      season.games = random.rand(20)
      season.ratingSum = random.rand(4 * season.games .. 9 * season.games)
    memory.writePlayer(id, player)

proc compareLevels(computer: Computer) =
  for (day, month) in days:
    for i, number in [day, month]: computer.memory.write(todayAt[i], uint8(number))
    let game = computer.memory.readGame
    for id, player in game.players:
      let expected = int(computer.call(findLevelAt, {eax: int(id)}) and 0xFFFF)
      let found = game.seemingLevel(player, {noPrime, skippedSkills})
      if found != expected:
        raise newException(Mismatch, "player $1 on day $2 of month $3: $4, not $5".format(
          id, day, month, found, expected))

proc compareLevels(pair: Pair) =
  pair.setForgotten
  let computer = pair.original.computer
  pair.original.perform(proc () = computer.compareLevels)
  pair.close

suite "how good players seem":
  test "is the same as in the original":
    compareLevels(newPair(matchDay, varyPlayers))
