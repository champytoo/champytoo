## National squads in the place of the original's.

import std/[options]
import ../io/texts
import ../mode/national_squads
import ../original_saves/[guest_memory, layout, live_game, live_random]
import ../sim/fixtures
import ../ui/national_squads as squad_words
import computer, fixes, fixtures_bridge, partial_game, processor, stand_ins

const
  visitCountriesAt* = 0x4C400'u32 ## each day; with 1 in `eax`, only to see if somebody forgot it
  callUpAt* = 0x4C744'u32
  replaceMissingAt* = 0x4CC0C'u32
  findGatheringAt* = 0x4D798'u32
  onlyChecks = 1
  mostDays = 127

type LiveAssociations* = ref object of Associations
  ## Those of the game in progress.
  computer: Computer
  partial*: PartialGame
  luck: Random

template memory*(associations: LiveAssociations): untyped = associations.computer.memory

method game*(associations: LiveAssociations): var Game = associations.partial.game

method random*(associations: LiveAssociations): var Random = associations.luck

proc readTeams*(associations: LiveAssociations) =
  ## All that has to be known before the players of a country are looked at.
  let partial = associations.partial
  partial.refreshFacts
  for number in 0 ..< associations.memory.countClubs: partial.refreshLedClub(ClubId(number))
  for number in 0 ..< associations.memory.countCompetitions:
    partial.refresh(CompetitionId(number))

method look(associations: LiveAssociations; players: seq[PlayerId]) =
  for id in players: associations.partial.refresh(id)

method listPlayers(associations: LiveAssociations; country: ClubId): seq[PlayerId] =
  result = associations.memory.listNationals(country)
  associations.look(result)

method fixturesOn(associations: LiveAssociations): FixturesOn =
  associations.partial.newFixtureReader(associations.memory, needsTeams = false)

method readNames(associations: LiveAssociations; team: ClubId; players: seq[PlayerId]) =
  associations.partial.refreshWithNames(team)
  for id in players: associations.partial.refreshWithNames(id)

method lookAt(associations: LiveAssociations; club: ClubId) =
  associations.partial.refreshLedClub(club)

method openRandom*(associations: LiveAssociations) =
  associations.luck = associations.memory.readRandom

method closeRandom*(associations: LiveAssociations) =
  associations.memory.writeRandom(associations.luck)

method store*(associations: LiveAssociations; players: seq[PlayerId]; teams: seq[ClubId]) =
  for id in players: associations.memory.writePlayer(id, associations.game.players[id])
  for id in teams: associations.memory.writeClub(id, associations.game.clubs[id])

proc findGathering*(associations: LiveAssociations; team: ClubId): Gathering =
  associations.game.findGathering(team, associations.partial.newFixtureReader(
    associations.memory, needsTeams = false))

proc readCompetitions*(associations: LiveAssociations) =
  ## All that has to be known before somebody asks for the matches of a country.
  associations.partial.refreshFacts
  for number in 0 ..< associations.memory.countCompetitions:
    associations.partial.refresh(CompetitionId(number))

proc readNames*(associations: LiveAssociations; gathering: Gathering; team: ClubId) =
  ## All that has to be known before somebody says what a squad is for.
  for id in gathering.listOpponents(team): associations.partial.refreshWithNames(id)
  for fixture in gathering.fixtures: associations.partial.refreshWithNames(fixture.competition)

method describe*(associations: LiveAssociations; gathering: Gathering; team: ClubId): string =
  ## What the squad is for, in words.
  associations.readNames(gathering, team)
  associations.game.describe(gathering, team)

func readMatches(game: Game; registers: Registers): Matches =
  ## The team, how many days its matches take and how many there are.
  let team = ClubId(registers.readShort(eax))
  Matches(team: team, country: (if game.clubs[team].isUnder21: game.clubs[team].nation.get
                                else: team),
          days: int(cast[int8](registers[ebx] and 0xFF)),
          count: int(cast[int8](registers[ecx] and 0xFF)))

proc writeGathering(associations: LiveAssociations; team: ClubId; registers: Registers): SquadTask =
  ## Answer the original. Where to is in the registers, and for the number of matches on the stack.
  const nothing = -1
  let memory = associations.memory
  let gathering = associations.findGathering(team)
  let countAt = memory.read(associations.computer.processor[esp] + 4, Address)
  let words = associations.describe(gathering, team)
  let days = if gathering.fixtures.len == 0: nothing else: gathering.days
  if words != "": memory.writeBytes(registers[edx], words.encode & "\0")
  memory.write(registers[ebx], int8(gathering.leastSquad))
  memory.write(registers[ecx], int8(min(days, mostDays)))
  memory.write(countAt, int8(gathering.fixtures.len))
  gathering.task

proc newAssociations*(computer: Computer; display: Display; keptBugs: set[Bug]): LiveAssociations =
  LiveAssociations(computer: computer, display: display, partial: computer.memory.newPartialGame,
                   keepsWrongDay: wrongDayForUnder21 in keptBugs)

template meet*(everybody: LiveAssociations; action: untyped) =
  ## Let the associations do something that concerns all teams and needs luck.
  everybody.readTeams
  everybody.openRandom
  action
  everybody.closeRandom

proc nameNationalSquads*(computer: Computer; associations: LiveAssociations) =
  ## Take over from now on.
  computer.standInFor(visitCountriesAt, proc (computer: Computer; registers: Registers): int32 =
    associations.meet:
      result = int32(associations.visitCountries((registers[eax] and 0xFF) == onlyChecks)))
  computer.standInFor(callUpAt, proc (computer: Computer; registers: Registers): int32 =
    associations.meet:
      associations.callUp(associations.game.readMatches(registers),
                          computer.memory.readText(registers[edx]).decode))
  computer.standInFor(replaceMissingAt, proc (computer: Computer; registers: Registers): int32 =
    associations.meet:
      associations.replaceMissing(associations.game.readMatches(registers),
                                  computer.memory.readText(registers[edx]).decode))
  computer.standInFor(findGatheringAt, stackArguments = 1, standIn = proc (computer: Computer;
      registers: Registers): int32 =
    associations.readCompetitions
    int32(ord(associations.writeGathering(ClubId(registers.readShort(eax)), registers))))
