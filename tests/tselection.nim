## The computer's choice of a team, and what it stands on, against the original's.

import std/[options, os, random, sequtils, strutils, unittest]
import host/[computer, guest_memory, layout, live_game, live_match, original, processor]
import host/selection_bridge
import sim/[foreigners, games, matches, selection, suitability, teams]
import match_maker, pairs, player, states

type
  Choice = object
    order: string
    result: string ## the club and the random numbers to come
  Choices = seq[Choice]

const
  rateAt = 0x742B8'u32
  isForeignAt = 0x67C60'u32
  randomNumber = 0x1E3C8'u32
  randomAt = 0xF6ED8'u32.listed
  clubsAt = 0x585260'u32.listed
  clubSize = 0x5BA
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
      let side = MatchSide(id div ratingRounds mod 2)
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

proc choose(computer: Computer; choices: var Choices; club: ClubId; side: MatchSide;
            isDuringMatch: bool; wish: int) =
  let start = clubsAt + uint32(int(club) * clubSize)
  computer.call(chooseTeamAt, {eax: int(club), edx: ord(side), ebx: ord(isDuringMatch), ecx: wish})
  choices.add Choice(
    order: "club $1, $2, during $3, wish $4".format(club, side, isDuringMatch, wish),
    result: computer.memory.readBytes(start, clubSize) & computer.memory.readBytes(randomAt, 4))

proc chooseFor(computer: Computer; choices: var Choices; game: Game; club: ClubId;
               phase: MatchPhase) =
  ## The teams of a club for everything that it may want.
  let side = MatchSide(int(club) div 2 mod 2)
  computer.memory.setTeam(side, club, phase)
  for round in 1 .. (if game.isLedByHuman(club): humanRounds else: wishCount):
    computer.choose(choices, club, side, isDuringMatch = false, round mod wishCount)
    computer.call(randomNumber, {eax: 1})

proc chooseAll(computer: Computer): Choices =
  ## The teams of all clubs, as if each was about to play in the match of the state, or in none.
  ## First as they are, and then with all their players there.
  var random = initRand(1)
  for everybodyCanPlay in [false, true]:
    if everybodyCanPlay: computer.memory.makeAvailable
    let game = computer.memory.readGame
    for id, club in game.clubs:
      if club.squadSize < fewestPlayers: continue
      if int(id) mod 5 == 0: computer.memory.makeUpMatch(random)
      for phase in [noMatch, beforeMatch]: computer.chooseFor(result, game, id, phase)

proc changeInMatch(computer: Computer): Choices =
  ## What both teams of the match that is on would change, in many made-up situations.
  var random = initRand(1)
  let match = computer.memory.readMatch
  for i in 1 .. matchCount:
    computer.memory.makeUpMatch(random)
    for side in MatchSide:
      computer.choose(result, match.teams[side].club.get, side, isDuringMatch = true,
                      i mod wishCount)

proc inComputer(player: player.Player; work: proc (computer: Computer) {.nimcall, gcsafe.}) =
  ## Do something in a computer that is of no use after it.
  player.perform(proc () = work(player.computer))
  player.original.close

proc compareChoices(pair: Pair; work: proc (computer: Computer): Choices {.nimcall, gcsafe.}) =
  ## Let the original and the port do the same, and compare each choice, and then all memory.
  var results: array[2, ref Choices]
  for i, player in [pair.original, pair.port]:
    let choices = new Choices
    results[i] = choices
    let computer = player.computer
    player.perform(proc () = choices[] = work(computer))
  check results[0][].len == results[1][].len
  for (expected, found) in zip(results[0][], results[1][]):
    for offset, value in expected.result:
      if found.result[offset] != value:
        raise newException(Mismatch, "$1: byte $2 is $3, not $4".format(
          expected.order, offset.toHex(3), ord(found.result[offset]), ord(value)))
  echo "    ", results[0][].len, " choices"
  pair.compareEverything

suite "the computer's choice of a team":
  test "rates players as the original does":
    for state in [inMatch, matchDay]: restore(state, originalOnly).inComputer(compareRatings)

  test "knows who is a foreigner":
    restore(matchDay, originalOnly).inComputer(compareForeigners)

  test "is the original's for every club":
    newPair(matchDay).compareChoices(chooseAll)

  test "is the original's later in a season":
    if fileExists(someMonth): newPairFrom(someMonth).compareChoices(chooseAll)
    else: skip()

  test "is the original's for changes during a match":
    newPair(inMatch).compareChoices(changeInMatch)
