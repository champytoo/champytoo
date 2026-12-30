## Who is there for a match, and whom the computer chooses, against the original's.

import std/[options, os, random, sequtils, strutils]
import helpers/[match_days, pairs, player, states, suites]
import host/[addresses, club_bridges, computer, live_game, processor]
import original_saves/[fixture_reader, game_reader, original_memory]
import sim/[games, lists, teams]
import sim/competitions/[competition_ranks, fixtures]
import sim/matches/[matches, pitch]
import sim/teams/[availability, formations, selection, squads, suitability]

# --- The choice of a team ---
# The computer's choice of a team, and what it stands on, against the original's.

const
  rateAt = 0x742B8'u32
  isForeignAt = 0x67C60'u32
  (forTeamNumber, forBenchNumber) = (2, 3) ## how the original names what a rating is for
  nothing = 0xFF
  someMonth = stateFolder / "season" / "1998-03" ## without a human manager
  wishCount = ord(high(Wish)) + 1
  fewestPlayers = 11
  humanRounds = 100 ## there chance has a say
  matchCount = 300
  ratingRounds = 20 ## each player in one of them
  placesEach = 6
  madeUpPlayers = 20

proc compareRating(computer: Computer; ratings: Ratings; id, i: int; side: MatchSide;
                   shirt: int) =
  ## Compare the rating of a player for one of many places, runs and uses.
  let place = (id + i * 5) mod 31
  let run = if i mod 3 == 0: place else: (place + i) mod 30
  let spot = Spot(place: place, run: run, isOnBench: i == placesEach)
  let expected = computer.call(rateAt, {eax: id, edx: place, ebx: run,
    ecx: (if spot.isOnBench: forBenchNumber else: forTeamNumber)}, ord(side),
    if shirt == 0: nothing else: shirt) and 0xFFFF
  if (ratings.at(spot) and 0xFFFF) != expected:
    raise newException(Mismatch, "player $1 for $2 with shirt $3: $4, not $5".format(
      id, spot, shirt, ratings.at(spot), expected))

proc compareRatings(computer: Computer) =
  ## All players in made-up matches.
  var random = initRand(1)
  let game = computer.memory.readGame
  for round in 0 ..< ratingRounds:
    computer.memory.makeUpMatch(random)
    let match = computer.memory.readMatch
    for id in countup(round, game.players.len + madeUpPlayers - 1, ratingRounds):
      let side = homeSide.after(id div ratingRounds mod 2)
      let shirt = (id + round) mod 17
      let occasion = game.findOccasion(match, match.teams[side].club.get(ClubId(0)), side)
      let appearance = if shirt == 0: none(Appearance)
                       else: some(match.teams[side].appearances[shirt])
      let ratings = computer.memory.readPlayer(PlayerId(id)).rate(occasion, appearance)
      for i in 1 .. placesEach: computer.compareRating(ratings, id, i, side, shirt)

proc compareForeigners(computer: Computer) =
  ## Every player in a club of each country that the rule names or that has leagues.
  let game = computer.memory.readGame
  var countries: seq[ClubId]
  for league in game.leagues: countries.add league.nations[0]
  for nation in game.specialNations: countries.add nation.get
  for country in countries:
    for team, club in game.clubs:
      if club.nation != some(country): continue
      for id, player in game.players:
        let answer = computer.call(isForeignAt, {eax: int(id), edx: int(team)}) and 0xFF
        if game.isForeigner(player, team) != (answer != 0):
          raise newException(Mismatch, "player " & $id & " in team " & $team)
      break

proc choose(computer: Computer; notes: var seq[Note]; club: ClubId; side: MatchSide;
            isDuringMatch: bool; wish: int) =
  let start = clubsAt + uint32(int(club) * clubSize)
  computer.call(pickTeamAt, {eax: int(club), edx: ord(side), ebx: ord(isDuringMatch), ecx: wish})
  notes.add Note(
    what: "club $1, $2, during $3, wish $4".format(club, side, isDuringMatch, wish),
    result: computer.memory.readBytes(start, clubSize) & computer.memory.readBytes(randomAt, 4))

proc chooseFor(computer: Computer; notes: var seq[Note]; game: Game; club: ClubId;
               phase: MatchPhase) =
  ## The teams of a club for everything that it may want.
  let side = homeSide.after(int(club) div 2 mod 2)
  computer.memory.setTeam(side, club, phase)
  for round in 1 .. (if game.isLedByHuman(club): humanRounds else: wishCount):
    computer.choose(notes, club, side, isDuringMatch = false, round mod wishCount)
    computer.call(drawNumberAt, {eax: 1})

proc chooseAll(computer: Computer): seq[Note] =
  ## The teams of all clubs, as if each was about to play in the match of the state, or in none.
  ## First as they are, and then with all their players there.
  var random = initRand(1)
  result = @[]
  for everybodyCanPlay in [false, true]:
    if everybodyCanPlay: computer.memory.makeAvailable
    let game = computer.memory.readGame
    for id, club in game.clubs:
      if club.squadSize < fewestPlayers: continue
      if int(id) mod 5 == 0: computer.memory.makeUpMatch(random)
      for phase in [noMatch, beforeMatch]: computer.chooseFor(result, game, id, phase)

proc changeInMatch(computer: Computer): seq[Note] =
  ## What both teams of the match that is on would change, in many made-up situations.
  var random = initRand(1)
  let match = computer.memory.readMatch
  result = @[]
  for i in 1 .. matchCount:
    computer.memory.makeUpMatch(random)
    for side in MatchSide:
      computer.choose(result, match.teams[side].club.get, side, isDuringMatch = true,
                      i mod wishCount)

proc compareChoices(pair: Pair; work: proc (computer: Computer): seq[Note] {.nimcall, gcsafe.}) =
  ## Let the original and ChampyToo choose the same teams, and compare each, and then all memory.
  pair.doBoth(work)
  pair.compareEverything

suite "the computer's choice of a team":
  test "rates players as the original does":
    for state in [inMatch, matchDay]: restore(state, originalOnly).inComputer(compareRatings)

  test "knows who is a foreigner":
    restore(matchDay, originalOnly).inComputer(compareForeigners)

  test "is the original's for every club":
    newPair(matchDay).compareChoices(chooseAll)

  test "is the original's later in a season":
    if fileExists(someMonth): newPair(someMonth).compareChoices(chooseAll)
    else: skip()

  test "is the original's for changes during a match":
    newPair(inMatch).compareChoices(changeInMatch)

# --- Who is there ---
# Whether players are there for a match.

const
  eligibilitiesAt = 0x8D ## of a player, a byte for each competition

proc vary(memory: OriginalMemory; id: PlayerId; number: int) =
  ## Let there be players of each kind: called up or not, banned now or later.
  var player = memory.readPlayer(id)
  player.callUp = notCalledUp.after(number mod 4)
  player.bans[domesticBan] = Ban(matches: number mod 3)
  if number mod 2 == 0: player.bans[domesticBan].start = some(Date(day: 12, month: 10, year: 1997))
  player.bans[europeanBan] = Ban(matches: number mod 2)
  memory.writePlayer(id, player)

proc askAboutCountries(computer: Computer; days: Slice[int]): seq[Note] =
  ## Who of the national teams is away on these days?
  let memory = computer.memory
  let game = memory.readGame
  result = @[]
  for day in days:
    memory.write(todaysDayAt, uint8(day))
    var number = 0
    for team in ids(game.clubs):
      if not (game.isNational(team) or game.clubs[team].isUnder21): continue
      for id in game.clubs[team].squadPlayers:
        inc number
        if number mod 7 != 0 or game.players[id].club.isNone: continue
        memory.vary(id, number div 7)
        let answer = computer.call(isAwayAt, {eax: int(id)}) and 0xFF
        result.add Note(what: $day & " " & $id, result: $answer)

proc makeCupsOfPlayoffs(memory: OriginalMemory) =
  ## Let the playoffs count as cups, as those of some countries do.
  let game = memory.readGame
  for id, competition in game.competitions:
    if not game.isPlayoff(id): continue
    var changed = competition
    changed.kind = domesticCup
    memory.writeCompetition(id, changed)

proc askAboutCups(computer: Computer): seq[Note] =
  ## Who may play in the cups and leagues?
  let memory = computer.memory
  memory.makeCupsOfPlayoffs
  let game = memory.readGame
  let teams = memory.readFixtures(firstMatchDay).mapIt(it.teams[homeSide])
  result = @[]
  for i, team in teams:
    for j, id in toSeq(game.clubs[team].squadPlayers):
      memory.vary(id, i + j)
      if j mod 3 == 0: # He is on loan, from a club that is often in the same competitions.
        var player = memory.readPlayer(id)
        (player.isOnLoan, player.loanClub, player.club) = (true, some(team), some(teams[^(i + 1)]))
        memory.writePlayer(id, player)
      for competition in ids(game.competitions):
        if (int(competition) + j) mod 5 != 0: continue
        let place = playerTable.start.listed +
          Address(int(id) * playerTable.size + eligibilitiesAt + int(competition))
        memory.write(place, uint8((i + j + int(competition)) mod 5))
        for (routine, registers) in [
            (findBanAt, @[(eax, int(id)), (edx, int(competition))]),
            (findBanAt, @[(eax, int(id)), (edx, -1)]),
            (findCupBarAt, @[(eax, int(id)), (edx, int(team)), (ebx, int(competition))])]:
          let answer = computer.call(routine, registers) and 0xFF
          result.add Note(what: $(routine, id, competition), result: $answer)

suite "players for a match":
  test "are away with their countries as in the original":
    for (month, days) in [("1997-10", 8 .. 12), ("1998-03", 22 .. 26), ("1998-04", 19 .. 23)]:
      let path = seasonFolder / month
      if fileExists(path):
        let pair = newPair(path)
        pair.doBoth(proc (computer: Computer): seq[Note] = computer.askAboutCountries(days))
        pair.compareEverything
      else: skip()

  test "are banned and cup tied as in the original":
    let path = seasonFolder / "1997-10"
    if fileExists(path):
      let pair = newPair(path)
      pair.doBoth(askAboutCups)
      pair.compareEverything
    else: skip()

# --- The pitch ---
# The tables of the pitch, against those that the original works out when it starts.

const
  presencesAt = 0xA07676'u32
  distancesAt = 0xA07C84'u32
  runLengthsAt = 0xA06EF4'u32

suite "pitch":
  let memory = restore(mainMenu).computer.memory

  proc read(table: uint32; row, column, rowLength: int): int =
    int(memory.read(table.listed + uint32(2 * (row * rowLength + column)), int16))

  test "who is where":
    for place in goalPlace .. lastPlace:
      for zone in low(Zone) .. high(Zone):
        check presence(place, zone, leansLeft = true) == presencesAt.read(place, zone, 25)

  test "how far it is":
    for start in low(Zone) .. high(Zone):
      for target in low(Zone) .. high(Zone):
        check distance(start, target) == distancesAt.read(start, target, 25)
    for place in goalPlace .. lastPlace:
      for run in goalPlace .. lastPlace:
        check runLength(place, run, leansLeft = true) == runLengthsAt.read(place, run, 31)
