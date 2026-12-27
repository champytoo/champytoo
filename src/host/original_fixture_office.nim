## The fixture office in the original's memory, with what only the original can do so far.

import std/[options, sets]
import ../io/[competition_layouts, records]
import ../mode/fixture_office
import ../sim/[random, teams]
import computer, guest_memory, layout, live_fixtures, live_game, live_random,
    partial_game, processor, table_places

type
  Knowledge = ref object
    ## What was read of the game since the work began.
    partial: PartialGame
    clubs: HashSet[ClubId]
    clubsWithNames: HashSet[ClubId]
  OriginalFixtureOffice* = ref object of FixtureOffice
    computer: Computer
    known: Knowledge

const
  namedGround = 0x18BB78'u32.listed ## a text, empty if there is none
  findByName = 0x1B970'u32
  (clubNames, nationalNames) = (1, 2) ## the kinds of names to look for
  nobodyAt = 0xA3AF40'u32.listed ## what the search for a club returns if there is none
  hostAt = 0x674'u32 ## in a competition
  homeAt = 0x1C'u32 ## in a club: the country, or for a country the continent
  progressAt = 0x321'u32 ## in a club, for each competition
  progressSize = 3
  giveMoney = 0x33E6C'u32
  cupPrize = 0 ## the kind of prize
  drawPage = 0x30418'u32
  findInRound = 0x321F0'u32
  tablePage = 0x68750'u32
  loadReport = 0x3BDF4'u32
  matchPage = 0x20868'u32
  currentMatch = 0xA42B1C'u32.listed
  currentMatchSize = 0x887
  nothing = 0xE6508'u32.listed ## an empty text
  chooseTeam = 0x753A0'u32
  clubKind = 1 ## which teams are listed first
  cancelledAt = 0xD9'u32 ## in a club

proc learn(known: Knowledge; club: ClubId) =
  ## Read a club, but only once.
  if not known.clubs.containsOrIncl(club): known.partial.refreshGround(club)

proc newFixtureOffice*(computer: Computer): OriginalFixtureOffice =
  ## An office that knows nothing yet.
  let memory = computer.memory
  let known = Knowledge(partial: memory.newPartialGame)
  result = OriginalFixtureOffice(computer: computer, known: known)
  result.fixturesOn = proc (date: Date; club: Option[ClubId]): seq[Fixture] =
    result = memory.readFixtures(date, club)
    {.cast(noSideEffect).}: # the game stays the same, only the port's copy changes
      for fixture in result:
        for team in fixture.teams: known.learn(team)
        known.learn(fixture.ground)
  result.leagueDays = proc (date: Date; division: CompetitionId): LeagueUse =
    memory.readLeagueUse(date, division)

method lookAgain(office: OriginalFixtureOffice) =
  office.known.clubs.clear
  office.known.clubsWithNames.clear
  office.known.partial.refreshFacts
  office.known.partial.refreshCompetitions

method game(office: OriginalFixtureOffice): lent Game = office.known.partial.game

method refresh(office: OriginalFixtureOffice; teams: openArray[ClubId]) =
  for team in teams:
    if not office.known.clubsWithNames.containsOrIncl(team):
      office.known.clubs.incl team
      office.known.partial.refreshWithNames(team)
      office.known.partial.refreshLeader(team)

method refreshGrounds(office: OriginalFixtureOffice) =
  for number in 0 ..< office.computer.memory.countClubs: office.refresh([ClubId(number)])

method readRandom(office: OriginalFixtureOffice): Random = office.computer.memory.readRandom

method storeRandom(office: OriginalFixtureOffice; random: Random) =
  office.computer.memory.writeRandom(random)

method addFixture(office: OriginalFixtureOffice; fixture: Fixture) =
  office.computer.memory.addFixture(fixture)

method changeFixture(office: OriginalFixtureOffice; fixture: Fixture) =
  office.computer.memory.changeFixture(fixture)

method removeFixture(office: OriginalFixtureOffice; fixture: Fixture) =
  office.computer.memory.removeFixture(fixture.date, fixture.place)

method orderFixtures(office: OriginalFixtureOffice; date: Date; order: seq[int]) =
  office.computer.memory.orderFixtures(date, order)

method takeNamedGround(office: OriginalFixtureOffice): Option[ClubId] =
  ## The name can be that of a club or of a country.
  let memory = office.computer.memory
  if memory.read(namedGround, uint8) == 0: return
  proc find(kind: int): int =
    let found = office.computer.call(findByName, {eax: int(namedGround), edx: kind})
    int(cast[int16](found and 0xFFFF))
  var id = find(clubNames)
  if id == int(memory.read(nobodyAt, int16)) or memory.readClub(ClubId(id)).isUnder21:
    id = find(nationalNames)
  if id < 0:
    raise newException(ValueError, "there is no ground of " & memory.readText(namedGround))
  memory.write(namedGround, 0'u8)
  some(ClubId(id))

method moveRound(office: OriginalFixtureOffice; competition: CompetitionId; round: int;
                 home: ClubId) =
  ## The original takes the place of a country in the world for its own country. Then no ground is
  ## found and the match is at home after all, but the number stays.
  let memory = office.computer.memory
  var changed = office.game.competitions[competition]
  changed.rounds[round].groundRule = inHostCountry
  memory.writeCompetition(competition, changed)
  memory.write(competition.placeOf.address + hostAt,
               memory.read(home.placeOf.address + homeAt, int16))
  office.known.partial.game.competitions[competition] = memory.readCompetition(competition)

method noteLastMatch(office: OriginalFixtureOffice; competition: CompetitionId; date: Date) =
  var changed = office.game.competitions[competition]
  changed.lastMatch = some(date)
  office.computer.memory.writeCompetition(competition, changed)
  office.known.partial.game.competitions[competition] = changed

proc openProgress(office: OriginalFixtureOffice; team: ClubId; competition: CompetitionId;
                  isWriting: bool): Record =
  let start = team.placeOf.address + progressAt + uint32(progressSize * int(competition))
  openRecord(office.computer.memory.place(start, progressSize), progressSize, isWriting)

method readProgress(office: OriginalFixtureOffice; team: ClubId;
                    competition: CompetitionId): Progress =
  office.openProgress(team, competition, isWriting = false).exchange(result)

method storeProgress(office: OriginalFixtureOffice; team: ClubId; competition: CompetitionId;
                     progress: Progress) =
  var fields = progress
  office.openProgress(team, competition, isWriting = true).exchange(fields)

method payPrize(office: OriginalFixtureOffice; team: ClubId; competition: CompetitionId;
                round: int) =
  let amount = cast[array[2, int32]](office.game.competitions[competition].prize)
  office.computer.call(giveMoney, {eax: int(team)}, int(amount[0]), int(amount[1]), cupPrize,
                       int(competition), round, 0, 0)

method showDraw(office: OriginalFixtureOffice; competition: CompetitionId) =
  office.computer.call(drawPage, {eax: int(competition)})

method listOwnTeams(office: OriginalFixtureOffice): seq[ClubId] =
  let partial = office.known.partial
  for number in 0 ..< office.computer.memory.countClubs:
    let team = ClubId(number)
    partial.refreshLedClub(team)
    if partial.game.isLedByHuman(team): result.add team

method findPlace(office: OriginalFixtureOffice; team: ClubId; competition: CompetitionId):
    Option[TablePlace] =
  office.computer.memory.findTablePlace(team, competition)

method isInRound(office: OriginalFixtureOffice; team: ClubId; competition: CompetitionId): bool =
  (office.computer.call(findInRound, {eax: int(competition), edx: int(team)}) and 0xFF) != 0

method showTable(office: OriginalFixtureOffice; competition: CompetitionId) =
  office.computer.call(tablePage, {eax: int(competition), edx: -1})

method showReport(office: OriginalFixtureOffice; report: int) =
  ## The page shows the match that is played, so keep that one meanwhile.
  let memory = office.computer.memory
  let current = memory.readBytes(currentMatch, currentMatchSize)
  office.computer.call(loadReport, {eax: int(memory.readSlot), edx: report - 1})
  office.computer.call(matchPage, {eax: int(nothing)})
  memory.writeBytes(currentMatch, current)

method chooseOpponent(office: OriginalFixtureOffice; team: ClubId): Option[ClubId] =
  let computer = office.computer
  computer.memory.write(textPlace, uint8(clubKind))
  let isNational = office.game.isNational(team)
  let opponent = cast[int16](computer.call(chooseTeam, {eax: int(textPlace), edx: ord(isNational),
                                                        ebx: int(team)}) and 0xFFFF)
  if opponent < 0: none(ClubId) else: some(ClubId(opponent))

method storeCancelled(office: OriginalFixtureOffice; team: ClubId; count: int) =
  office.computer.memory.write(team.placeOf.address + cancelledAt, int8(count))
