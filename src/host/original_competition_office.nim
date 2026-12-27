## The competition office in the original's memory, with what only the original can do so far.

import std/options
import ../io/texts
import ../mode/[competition_office, fixture_office]
import ../sim/[cup_draws, grounds, random]
import ../ui/page
import computer, fraction_calls, guest_memory, host_grounds, layout, live_draws, live_fixtures,
    live_game, live_random, live_tables, manager_careers, original_fixture_office,
    original_place_office, partial_game, processor

type OriginalCompetitionOffice = ref object of CompetitionOffice
  computer: Computer
  known: PartialGame

const
  expectedPlacesAt = 0xA6'u32 ## in a club, a byte for each competition
  giveMoney = 0x33E6C'u32
  placeMoney = 2 ## the kind of money
  currentPhotoAt = 0x97F400'u32.listed
  findByName = 0x1B970'u32
  (clubNames, countryNames) = (1, 2) ## the kinds of names to look for
  releaseManagerAt = 0x52F30'u32
  releasePlayerAt = 0x88528'u32
  toNoClub = 0xA3AF48'u32.listed ## the club that a player without one is at
  usualWageLimit = 0x8C6B4'u32
  standingOf = 0x7ABDC'u32
  nobody = -1
  lateEntrantsAt = 0xA44972'u32.listed
  losersAt = [0x5CB'u32, 0x5CD] ## in a competition
  internationalsAt = 0x11C'u32 ## in a player: eight bytes of matches, goals and the like
  keepHistoryAt = 0x327A8'u32
  printTableAt = 0x6993C'u32
  firstYear = 1900

proc newCompetitionOffice*(computer: Computer): CompetitionOffice =
  ## An office that knows nothing yet.
  OriginalCompetitionOffice(computer: computer, fixtures: computer.newFixtureOffice,
                            places: computer.newPlaceOffice,
                            known: computer.memory.newPartialGame)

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
  office.computer.call(standingOf, {eax: int(team), edx: ord(true), ebx: 0}).lowShort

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
  for i, side in [homeSide, awaySide]:
    result[side] = ClubId(office.computer.memory.read(cup.placeOf.address + losersAt[i], int16))

method forgetLosers(office: OriginalCompetitionOffice; cup: CompetitionId) =
  for place in losersAt: office.computer.memory.write(cup.placeOf.address + place, int16(nobody))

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
  office.computer.call(releaseManagerAt, {eax: int(team)})
  if manager.isNone: return
  let player = memory.readManager(manager.get).player
  if player.isSome:
    office.computer.call(releasePlayerAt, {eax: int(player.get),
                                           edx: int(memory.read(toNoClub, int16))})

method limitWage(office: OriginalCompetitionOffice; team: ClubId): float =
  office.computer.callForFraction(usualWageLimit, {eax: int(team), edx: nobody})

method keepHistory(office: OriginalCompetitionOffice; competition: CompetitionId;
                   winner, second: ClubId) =
  office.computer.call(keepHistoryAt, {eax: int(competition),
                                       edx: office.known.game.today.get.year - firstYear, ebx: 0,
                                       ecx: int(winner)}, int(second), 0)
