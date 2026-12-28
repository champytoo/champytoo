## The competition office in the original's memory, with what only the original can do so far.

import std/options
import ../io/texts
import ../mode/[competition_office, fixture_office]
import ../original_saves/[guest_memory, host_grounds, layout, live_draws, live_european_points,
                          live_fixtures, live_game, live_random, live_records, live_tables,
                          live_winners]
import ../sim/[cup_draws, grounds, market, random, wage_limits]
import ../ui/page
import boards_bridge, computer, disk, fraction_calls, live_moves, manager_careers,
    original_fixture_office, original_place_office, partial_game, processor

type OriginalCompetitionOffice = ref object of CompetitionOffice
  computer: Computer
  known: PartialGame
  live: LiveMarket ## for those who lose their clubs

const
  expectedPlacesAt = 0xA6'u32 ## in a club, a byte for each competition
  giveMoney = 0x33E6C'u32
  placeMoney = 2 ## the kind of money
  currentPhotoAt = 0x97F400'u32.listed
  findByName = 0x1B970'u32
  (clubNames, countryNames) = (1, 2) ## the kinds of names to look for
  nobody = -1
  lateEntrantsAt = 0xA44972'u32.listed
  internationalsAt = 0x11C'u32 ## in a player: eight bytes of matches, goals and the like
  printTableAt = 0x6993C'u32

proc newCompetitionOffice*(computer: Computer): CompetitionOffice =
  ## An office that knows nothing yet.
  OriginalCompetitionOffice(computer: computer, fixtures: computer.newFixtureOffice,
                            places: computer.newPlaceOffice,
                            known: computer.memory.newPartialGame,
                            live: computer.followMarket)

func lowShort(answer: int32): int = int(cast[int16](answer and 0xFFFF))

method begin(office: OriginalCompetitionOffice) =
  office.fixtures.lookAgain
  office.known.refreshFacts
  office.known.refreshCompetitions

method game(office: OriginalCompetitionOffice): var Game = office.known.game

method readGame(office: OriginalCompetitionOffice): Game = office.computer.memory.readGame

method printTable(office: OriginalCompetitionOffice; competition: CompetitionId; group: int) =
  office.computer.call(printTableAt,
                       {eax: int(competition),
                        edx: office.computer.memory.findTable(competition, group)})

method refresh(office: OriginalCompetitionOffice; team: ClubId) =
  office.known.refreshWithNames(team)
  office.known.refreshTeam(team)
  let manager = office.known.game.clubs[team].manager
  if manager.isSome:
    office.known.game.managers[manager.get] = office.computer.memory.readManager(manager.get)

method refreshClubs(office: OriginalCompetitionOffice) =
  for number in 0 ..< office.computer.memory.countClubs: office.known.refresh(ClubId(number))

method refreshGround(office: OriginalCompetitionOffice; team: ClubId) =
  office.known.refreshGround(team)

method storeCompetition(office: OriginalCompetitionOffice; competition: CompetitionId) =
  office.computer.memory.writeCompetition(competition, office.game.competitions[competition])
  office.fixtures.lookAgain

method store(office: OriginalCompetitionOffice; team: ClubId) =
  template game: untyped = office.known.game
  let memory = office.computer.memory
  memory.writeClub(team, game.clubs[team])
  for i in 0 ..< game.clubs[team].squadSize:
    let member = game.clubs[team].squad[i]
    if member.isSome: memory.writePlayer(member.get, game.players[member.get])
  let manager = game.clubs[team].manager
  if manager.isSome: memory.writeManager(manager.get, game.managers[manager.get])

method readTable(office: OriginalCompetitionOffice; competition: CompetitionId;
                 group = 0): LeagueTable = office.computer.memory.readTable(competition, group)

method storeTable(office: OriginalCompetitionOffice; competition: CompetitionId; group: int;
                  table: LeagueTable) =
  office.computer.memory.writeTable(competition, group, table)

method storeFate(office: OriginalCompetitionOffice; spot: Spot; fate: Fate) =
  let memory = office.computer.memory
  var table = memory.readTable(spot.competition, spot.group)
  table.lines[spot.line].fate = fate
  memory.writeTable(spot.competition, spot.group, table)

func expectedPlaceAt(team: ClubId; competition: CompetitionId): Address =
  team.placeOf.address + expectedPlacesAt + uint32(competition)

method readExpectedPlace(office: OriginalCompetitionOffice; team: ClubId;
                         competition: CompetitionId): int =
  int(office.computer.memory.read(team.expectedPlaceAt(competition), int8))

method storeExpectedPlace(office: OriginalCompetitionOffice; team: ClubId;
                          competition: CompetitionId; place: int) =
  office.computer.memory.write(team.expectedPlaceAt(competition), int8(place))

method findStanding(office: OriginalCompetitionOffice; team: ClubId): int =
  office.live.lookAgain
  office.live.ask: market[team].pull

method startSeason(office: OriginalCompetitionOffice; competition: CompetitionId;
                   entrants: seq[ClubId]) =
  let memory = office.computer.memory
  memory.clearDraw(competition)
  memory.clearTables(competition)
  memory.writeEntrants(competition, entrants)
  office.known.refreshCompetitions

method readEntrants(office: OriginalCompetitionOffice; competition: CompetitionId): seq[ClubId] =
  office.computer.memory.readEntrants(competition)

method addEntrant(office: OriginalCompetitionOffice; competition: CompetitionId; team: ClubId) =
  let memory = office.computer.memory
  memory.writeEntrants(competition, memory.readEntrants(competition) & team)

method beginRound(office: OriginalCompetitionOffice; cup: CompetitionId; round: int) =
  office.computer.memory.beginRound(cup, round)
  office.known.refreshCompetitions
  office.fixtures.lookAgain

method beginKnockout(office: OriginalCompetitionOffice; cup: CompetitionId; round: int;
                     teams: seq[ClubId]) =
  office.computer.memory.beginKnockout(cup, round, teams)
  office.known.refreshCompetitions
  office.fixtures.lookAgain

method replaceEntrants(office: OriginalCompetitionOffice; cup: CompetitionId;
                       teams: seq[ClubId]) =
  office.computer.memory.writeEntrants(cup, teams)

method endDraws(office: OriginalCompetitionOffice; cup: CompetitionId) =
  office.computer.memory.endDraws(cup)

method readContenders(office: OriginalCompetitionOffice; cup: CompetitionId): seq[Contender] =
  office.computer.memory.readContenders(cup)

method readTies(office: OriginalCompetitionOffice; cup: CompetitionId): seq[Tie] =
  office.computer.memory.readTies(cup)

method storeTies(office: OriginalCompetitionOffice; cup: CompetitionId; ties: seq[Tie]) =
  office.computer.memory.storeTies(cup, ties)

method noteArranged(office: OriginalCompetitionOffice; cup: CompetitionId; tie: int) =
  office.computer.memory.noteArranged(cup, tie)

method storeSeeds(office: OriginalCompetitionOffice; cup: CompetitionId; seeds: seq[Seed]) =
  office.computer.memory.storeSeeds(cup, seeds)

method readSeeds(office: OriginalCompetitionOffice; cup: CompetitionId): seq[Seed] =
  office.computer.memory.readSeeds(cup)

method chooseHostGrounds(office: OriginalCompetitionOffice; competition: CompetitionId) =
  office.computer.memory.writeHostGrounds(office.readGame.chooseHostGrounds(competition))

method readHostGrounds(office: OriginalCompetitionOffice): seq[ClubId] =
  office.computer.memory.readHostGrounds

method readLosers(office: OriginalCompetitionOffice; cup: CompetitionId):
                  array[MatchSide, ClubId] =
  let losers = office.computer.memory.readLosers(cup)
  [homeSide: losers[0], awaySide: losers[1]]

method noteLoser(office: OriginalCompetitionOffice; cup: CompetitionId; team: ClubId) =
  office.computer.memory.noteLoser(cup, team)

method forgetLosers(office: OriginalCompetitionOffice; cup: CompetitionId) =
  office.computer.memory.forgetLosers(cup)

method forgetInternationals(office: OriginalCompetitionOffice) =
  let memory = office.computer.memory
  for number in 0 ..< memory.countPlayers:
    memory.write(PlayerId(number).placeOf.address + internationalsAt, 0'u64)

method countLateEntrants(office: OriginalCompetitionOffice): int =
  int(office.computer.memory.read(lateEntrantsAt, uint8))

method storeLateEntrants(office: OriginalCompetitionOffice; count: int) =
  office.computer.memory.write(lateEntrantsAt, uint8(count))

method readLastFinal(office: OriginalCompetitionOffice; competition: CompetitionId): LastFinal =
  let (winner, second) = office.computer.memory.readLastFinal(competition)
  LastFinal(winner: winner, second: second)

method enterDraw(office: OriginalCompetitionOffice; competition: CompetitionId;
                 teams: seq[ClubId]) =
  office.computer.memory.enterDraw(competition, teams)
  office.known.refreshCompetitions

method isOpen(office: OriginalCompetitionOffice; date: Date; division: CompetitionId): bool =
  office.computer.memory.readLeagueUse(date, division) == freeDay

method reserveDay(office: OriginalCompetitionOffice; date: Date; division: CompetitionId;
                  isPause: bool) =
  office.computer.memory.writeLeagueUse(date, division, if isPause: restDay else: takenDay)

method readRandom(office: OriginalCompetitionOffice): Random = office.computer.memory.readRandom

method storeRandom(office: OriginalCompetitionOffice; random: Random) =
  office.computer.memory.writeRandom(random)

method noteInCareer(office: OriginalCompetitionOffice; team: ClubId; event: CareerEvent;
                    facts: seq[int]) =
  var numbers: seq[float]
  for fact in facts: numbers.add float(fact)
  office.computer.noteInCareer(team, event, numbers)

method payForPlace(office: OriginalCompetitionOffice; team: ClubId; amount: float;
                   competition: CompetitionId; place: int) =
  let parts = amount.halves
  office.computer.call(giveMoney, {eax: int(team)}, parts[0], parts[1], placeMoney,
                       int(competition), 0, 0, place)

method choosePhoto(office: OriginalCompetitionOffice; photo: Photo) =
  if office.computer.disk.findPath(photo.file).isSome:
    office.computer.memory.writeBytes(currentPhotoAt, photo.file.encode & "\0")

proc findNamed(office: OriginalCompetitionOffice; name: string; kind: int): ClubId =
  office.computer.memory.writeBytes(textPlace, name.encode & "\0")
  ClubId(office.computer.call(findByName, {eax: int(textPlace), edx: kind}).lowShort)

method findTeamNamed(office: OriginalCompetitionOffice; name: string): ClubId =
  office.findNamed(name, clubNames)

method findCountryNamed(office: OriginalCompetitionOffice; name: string): ClubId =
  office.findNamed(name, countryNames)

method releaseManager(office: OriginalCompetitionOffice; team: ClubId) =
  let memory = office.computer.memory
  let manager = memory.readClub(team).manager
  if manager.isNone: return
  office.computer.newBoards.dismiss(team)
  let player = memory.readManager(manager.get).player
  if player.isSome: office.live.release(player.get)

method limitWage(office: OriginalCompetitionOffice; team: ClubId): float =
  office.refresh(team)
  let game {.cursor.} = office.known.game
  game.affordableWage(team, office.computer.memory.readStanding(game, team))

method keepHistory(office: OriginalCompetitionOffice; competition: CompetitionId;
                   winner, second: ClubId; hasFinal, isShared: bool) =
  ## Where no final decides, the original writes the first team of its list down as the host.
  let game {.cursor.} = office.known.game
  let host = if hasFinal: game.competitions[competition].host else: some(ClubId(0))
  office.computer.memory.addFinal(competition, PastFinal(
    year: game.today.get.year, host: host, winner: some(winner),
    runnerUp: some(second), isShared: isShared))

method readRewards(office: OriginalCompetitionOffice; competition: CompetitionId): Rewards =
  office.computer.memory.readRewards(competition)

method putFirst(office: OriginalCompetitionOffice; cup: CompetitionId; winner, loser: ClubId;
                count: int) = office.computer.memory.putFirst(cup, winner, loser, count)

method readSeason(office: OriginalCompetitionOffice; team: ClubId): SeasonBook =
  office.computer.memory.readSeason(team)

method storeSeason(office: OriginalCompetitionOffice; team: ClubId; book: SeasonBook) =
  office.computer.memory.writeSeason(team, book)

method notePointsForCountry(office: OriginalCompetitionOffice; team: ClubId; points: int) =
  office.computer.memory.notePoints(team, points)
