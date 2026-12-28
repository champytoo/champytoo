## The World Cup, the European Championship and their qualifiers by the port's rules: the same
## countries meet on the same days as in the original.

import std/[options, os]
import host/[computer, cups_bridge, live_clubs, live_game, live_players]
import original_saves/original_memory
import sim/[cup_draws, random, teams, tournaments]
import sim/games except Player
import cup_days, filled_tables, known_runs, leagues, pairs, player, states, suites, walks

const
  losersAt = [0x5CB'u32, 0x5CD] ## in a competition
  drawDay = on(1, 2)
  addressesOf = [worldCup: 0x94294'u32, worldCupQualifiers: 0x95E2C'u32,
                 worldCupPlayoffs: worldCupPlayoffsAt, europeanChampionship: 0x973E0'u32,
                 europeanQualifiers: 0x98140'u32,
                 internationalFriendlies: nationalFriendliesAt]
  inOrder = [worldCupQualifiers, worldCupPlayoffs, worldCup, europeanQualifiers,
             europeanChampionship, internationalFriendlies] ## as the original calls them

proc runAll(pair: Pair; date: Date) =
  ## Let all of them have a day.
  let game = pair.original.computer.memory.readGame
  for name in inOrder: pair.runOn(addressesOf[name], game.famous[name], $name, date)

proc expectLittle(memory: OriginalMemory; id: CompetitionId) =
  ## Let everybody expect about as much of the teams as is enough to go on.
  const expectedPlacesAt = 0xA6'u32 ## in a club, a byte for each competition
  for i, team in memory.readEntrants(id):
    memory.write(team.placeOf.address + expectedPlacesAt + uint32(id), uint8(11 + i mod 7))

proc finishGroups(pair: Pair; cup: FamousCompetition; seed: int) =
  ## Play almost all matches in the groups, and then the last ones.
  let memory = pair.original.computer.memory
  let id = memory.readGame.famous[cup]
  let last = memory.readGame.competitions[id].lastMatch.get
  for player in pair.players: player.computer.memory.expectLittle(id)
  for i, day in [last, last.dayAfter]:
    for player in pair.players:
      player.computer.memory.playGroups(id, seed + i, isOver = i == 1)
    pair.runAll(day)

proc readLosers(memory: OriginalMemory; cup: CompetitionId): array[2, int16] =
  ## Who has lost the semi-finals.
  result = default(array[2, int16])
  for i, place in losersAt: result[i] = memory.read(cup.placeOf.address + place, int16)

proc decide(memory: OriginalMemory; cup: CompetitionId; seed: int) =
  ## Chance decides who wins the matches between two teams, and who has lost the semi-finals.
  var random = Random(state: uint32(seed))
  var ties = memory.readTies(cup)
  let isSemiFinal = ties.len == 2
  for i, tie in ties.mpairs:
    if random.below(2) == 0: swap(tie.home, tie.away)
    if isSemiFinal: memory.write(cup.placeOf.address + losersAt[i], int16(tie.away.team.get))
    tie.away.team = none(ClubId)
  memory.storeTies(cup, ties)

proc playKnockouts(pair: Pair; cup: FamousCompetition; seed: int) =
  ## Play until nobody is left.
  let memory = pair.original.computer.memory
  let id = memory.readGame.famous[cup]
  var next = seed
  while memory.readContenders(id).len > 0:
    let losers = pair.port.computer.memory.readLosers(id)
    note($losers)
    if memory.readLosers(id) != losers:
      raise newException(Mismatch, $cup & ": others have lost the semi-finals")
    for player in pair.players: player.computer.memory.decide(id, next)
    pair.runAll(memory.readGame.competitions[id].lastMatch.get.dayAfter)
    inc next
    if memory.readGame.competitions[id].currentRound == 0: break # after the playoffs

proc playSeason(pair: Pair; seed: int) =
  ## Let everything between countries have the days on which it has something to do.
  let season = pair.original.computer.memory.readGame.season
  let winter = drawDay.dateIn(season)
  pair.runAll(seasonStart.dateIn(season))
  case season.inFourYears
  of afterWorldCup: pair.finishGroups(europeanQualifiers, seed)
  of withEuropeanChampionship:
    pair.finishGroups(europeanQualifiers, seed)
    pair.runAll(winter)
    pair.finishGroups(europeanChampionship, seed + 2)
    pair.playKnockouts(europeanChampionship, seed + 3)
  of afterEuropeanChampionship: pair.finishGroups(worldCupQualifiers, seed)
  of withWorldCup:
    pair.finishGroups(worldCupQualifiers, seed)
    pair.playKnockouts(worldCupPlayoffs, seed + 1)
    pair.runAll(winter)
    pair.finishGroups(worldCup, seed + 2)
    pair.playKnockouts(worldCup, seed + 3)

proc leaveTraces(memory: OriginalMemory) =
  ## Let all players have done something for their countries, and somebody have lost a semi-final.
  const internationalsAt = 0x11C'u32
  for number in 0 ..< memory.countPlayers:
    memory.write(PlayerId(number).placeOf.address + internationalsAt, 0x0101010101010101'u64)
  let cup = memory.readGame.famous[worldCup]
  for i, place in losersAt: memory.write(cup.placeOf.address + place, int16(i + 1))

proc weaken(memory: OriginalMemory) =
  ## Let the countries that choose first be ones that others do not travel to.
  let game = memory.readGame
  for id in game.clubs.ids:
    if not game.isNational(id) or not (game.isBritish(id) or game.isPlayed(id)): continue
    var club = game.clubs[id]
    (club.squadQuality, club.reputation, club.extraReputation, club.developed) = (150, 10, 0, 1)
    memory.writeClub(id, club)

proc findManager(memory: OriginalMemory; game: Game; team: ClubId) =
  ## Let somebody who is free lead a country.
  for id, manager in game.managers:
    if manager.club.isSome or manager.human.isSome or
        memory.readManager(id).club.isSome: continue
    var (club, chosen) = (game.clubs[team], manager)
    club.manager = some(id)
    chosen.club = some(team)
    memory.writeClub(team, club)
    memory.writeManager(id, chosen)
    return

proc appointPeople(memory: OriginalMemory) =
  ## Let people lead some national teams: two that hold a tournament, and one that has to qualify.
  let game = memory.readGame
  var teams = @[game.leagues[england].nations[0]]
  for name in [worldCup, europeanChampionship]:
    let host = game.competitions[game.famous[name]].host.get
    if host notin teams: teams.add host
  for number, team in teams:
    if game.clubs[team].manager.isNone: memory.findManager(game, team)
    memory.appoint(team, number)

proc letHostWin(memory: OriginalMemory) =
  ## Let the country that holds the next World Cup have won the last one.
  let game = memory.readGame
  let cup = game.famous[worldCup]
  memory.setLastFinal(cup, game.competitions[cup].host.get)

type Case = tuple
  countries: set[Country]
  snapshot: string
  season: int
  hasPeople, isHolderHost: bool

const
  british = {england, scotland, germany}
  coastal = {netherlands, belgium, portugal}
  cases: seq[Case] = @[
    (british, "1997-07", 1997, true, false), (british, "1998-07-16", 1998, false, false),
    (coastal, "1999-07-16", 1999, true, false), (coastal, "2000-07-16", 2000, true, false),
    (british, "2000-07-16", 2001, false, false), (coastal, "2000-07-16", 2005, true, true)]

suite "Tournaments of countries":
  for i, (countries, snapshot, season, hasPeople, isHolderHost) in cases:
    comparedTest "are the same in " & $season & " for " & $countries:
      let path = countries.seasonsFolder / snapshot
      if fileExists(path):
        let pair = newLeaguePair(path)
        for player in pair.players:
          player.setSeason(season)
          player.computer.memory.leaveTraces
          if season == 1998: player.computer.memory.weaken
          if hasPeople: player.computer.memory.appointPeople
          if isHolderHost: player.computer.memory.letHostWin
        pair.playSeason(seed = 10 * i)
        pair.compareLeagues
      else: skip()
