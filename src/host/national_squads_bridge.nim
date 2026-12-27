## National squads in the place of the original's: whom the managers of countries call up, and what
## the people who play have to do about theirs.

import std/[options, sequtils, sets]
import ../io/texts
import ../sim/[gatherings, games, national_squads, squads, teams]
import ../ui/[display, national_squads as squad_words]
import computer, fixes, fixtures_bridge, guest_memory, layout, live_game, live_random, partial_game,
    processor, stand_ins

const
  visitCountriesAt* = 0x4C400'u32 ## each day; with 1 in `eax`, only to see if somebody forgot it
  callUpAt* = 0x4C744'u32
  replaceMissingAt* = 0x4CC0C'u32
  findGatheringAt* = 0x4D798'u32
  onlyChecks = 1
  mostDays = 127

type Associations* = ref object
  ## The associations of all countries.
  computer: Computer
  display: Display
  partial*: PartialGame
  keepsWrongDay: bool ## of the matches of clubs, as `wrongDayForUnder21` says

template game*(associations: Associations): untyped = associations.partial.game

template memory*(associations: Associations): untyped = associations.computer.memory

proc readTeams*(associations: Associations) =
  ## All that has to be known before the players of a country are looked at.
  let partial = associations.partial
  partial.refreshFacts
  for number in 0 ..< associations.memory.countClubs: partial.refreshLedClub(ClubId(number))
  for number in 0 ..< associations.memory.countCompetitions:
    partial.refresh(CompetitionId(number))

func findYoungTeam*(game: Game; country: ClubId): Option[ClubId] =
  ## The team of the players under 21.
  for id, club in game.clubs:
    if club.isUnder21 and club.nation == some(country): return some(id)

proc readPlayers(associations: Associations; country: ClubId): seq[PlayerId] =
  result = associations.memory.listNationals(country)
  for id in result: associations.partial.refresh(id)

proc store*(associations: Associations; players: openArray[PlayerId]; teams: openArray[ClubId]) =
  for id in players: associations.memory.writePlayer(id, associations.game.players[id])
  for id in teams: associations.memory.writeClub(id, associations.game.clubs[id])

proc findGathering*(associations: Associations; team: ClubId): Gathering =
  associations.game.findGathering(team, associations.partial.newFixtureReader(
    associations.memory, needsTeams = false))

proc readCompetitions*(associations: Associations) =
  ## All that has to be known before somebody asks for the matches of a country.
  associations.partial.refreshFacts
  for number in 0 ..< associations.memory.countCompetitions:
    associations.partial.refresh(CompetitionId(number))

proc describe*(associations: Associations; gathering: Gathering; team: ClubId): string =
  ## What the squad is for, in words.
  for id in gathering.listOpponents(team): associations.partial.refreshWithNames(id)
  for fixture in gathering.fixtures: associations.partial.refreshWithNames(fixture.competition)
  associations.game.describe(gathering, team)

proc tell(associations: Associations; team: ClubId; players: seq[PlayerId]; squad: string;
          message: proc (game: Game; team: ClubId; players: seq[PlayerId]; squad: string): Message
            {.nimcall, noSideEffect, gcsafe.}) =
  ## Tell the people who play which of their players have to go. Without words for the squad, nobody
  ## hears of it.
  let own = players.filterIt(associations.game.isLedByHuman(associations.game.players[it].club.get))
  if own.len == 0 or squad == "": return
  associations.partial.refreshWithNames(team)
  for id in own: associations.partial.refreshWithNames(id)
  associations.display.tell(message(associations.game, team, own, squad))

proc callUpTeam(associations: Associations; matches: Matches; members: seq[PlayerId];
                clubsFrom: Date; squad: string) =
  ## Name a squad. Clubs whose next match is soon after a day keep their young players.
  var start = clubsFrom
  let fixturesOn = associations.partial.newFixtureReader(associations.memory, needsTeams = true)
  proc isBusy(club: ClubId): bool =
    let match = associations.game.findClubMatch(club, start, fixturesOn)
    if associations.keepsWrongDay: start = match.date
    match.isSoon
  var random = associations.memory.readRandom
  let players = associations.game.callUp(matches, members, isBusy, random)
  associations.memory.writeRandom(random)
  associations.store(players, [matches.team])
  associations.tell(matches.team, players, squad, tellCalledUp)

proc callUp*(associations: Associations; matches: Matches; squad: string) =
  ## Let the computer call up new squads for a country: the first one, unless a person does that,
  ## and that of the players under 21 if they have a match soon.
  let country = matches.country
  let members = associations.readPlayers(country)
  associations.game.sendHome(country, members)
  associations.store(members, [])
  let today = associations.game.today.get
  if not associations.game.isLedByHuman(country):
    associations.callUpTeam(matches, members, today, squad)
  let team = associations.game.findYoungTeam(country)
  if team.isNone: return
  let match = associations.game.findUnder21Match(team.get, associations.partial.newFixtureReader(
    associations.memory, needsTeams = false))
  if not match.isDue: return
  var next = matches
  next.team = team.get
  associations.callUpTeam(next, members, match.date, squad)

proc replaceMissing(associations: Associations; matches: Matches; squad: string) =
  ## Call up others for those who have withdrawn, and then for those whom the first team has taken
  ## from the one below.
  let members = associations.readPlayers(matches.country)
  let isFirstTeam = matches.team == matches.country
  let youngTeam = if isFirstTeam: associations.game.findYoungTeam(matches.country)
                  else: none(ClubId)
  var random = associations.memory.readRandom
  let replacements = associations.game.replaceMissing(matches, members, youngTeam, random)
  associations.memory.writeRandom(random)
  associations.store(members, [matches.team, youngTeam.get(matches.team)])
  associations.tell(matches.team, replacements.players, squad, tellAdded)
  if youngTeam.isSome and
      (replacements.tookYoungster or associations.game.isLedByHuman(matches.team)):
    var next = matches
    next.team = youngTeam.get
    associations.replaceMissing(next, squad = "")

proc askForSquad(associations: Associations; team: ClubId; gathering: Gathering) =
  ## Remind a person that it is time to name a squad.
  associations.display.tell(askForSquad(team, associations.describe(gathering, team),
                                        gathering.leastSquad))
  associations.game.clubs[team].missing = 0
  associations.store([], [team])

proc checkSquad(associations: Associations; team: ClubId; gathering: Gathering): bool =
  ## Has a person named a squad as they should? Then its players are glad.
  template club: untyped = associations.game.clubs[team]
  let problem = findProblem(club.squadSize, gathering.leastSquad)
  if problem.isSome:
    associations.display.tell(complain(team, associations.describe(gathering, team), problem.get,
                                       club.squadSize, gathering.leastSquad))
    return false
  let players = toSeq(club.squadPlayers)
  var random = associations.memory.readRandom
  for id in players:
    associations.partial.refresh(id)
    associations.game.please(id, usualPleasure, random)
  associations.memory.writeRandom(random)
  associations.store(players, [])
  true

proc changeSquads(associations: Associations; team: ClubId; gathering: Gathering) =
  ## Do what is to be done today about the squads of a country.
  func isMissing(id: ClubId): bool = associations.game.clubs[id].missing != 0
  var matches = Matches(team: team, country: team, count: gathering.fixtures.len,
                        days: gathering.days)
  case gathering.task
  of leaveSquad, waitForMatches, noMatches: discard
  of nameSquad: associations.callUp(matches, associations.describe(gathering, team))
  of SquadTask.replaceMissing:
    if not isMissing(team):
      let youngTeam = associations.game.findYoungTeam(team)
      if youngTeam.isNone or not isMissing(youngTeam.get): return
      matches.team = youngTeam.get
    associations.replaceMissing(matches, associations.describe(gathering, team))

proc visitCountries(associations: Associations; onlyChecks: bool): bool =
  ## Go through all countries. Returns whether everybody has named their squad.
  result = true
  associations.readTeams
  for number in 0 ..< associations.game.clubs.len:
    let team = ClubId(number)
    if not associations.game.isNational(team) or associations.game.clubs[team].isUnder21: continue
    let gathering = associations.findGathering(team)
    if gathering.task == nameSquad and associations.game.isLedByHuman(team):
      if not onlyChecks: associations.askForSquad(team, gathering)
      elif not associations.checkSquad(team, gathering): result = false
    if not onlyChecks: associations.changeSquads(team, gathering)

func readMatches(game: Game; registers: Registers): Matches =
  ## The team, how many days its matches take and how many there are.
  let team = ClubId(registers.readShort(eax))
  Matches(team: team, country: (if game.clubs[team].isUnder21: game.clubs[team].nation.get
                                else: team),
          days: int(cast[int8](registers[ebx] and 0xFF)),
          count: int(cast[int8](registers[ecx] and 0xFF)))

proc writeGathering(associations: Associations; team: ClubId; registers: Registers): SquadTask =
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

proc newAssociations*(computer: Computer; display: Display; keptBugs: set[Bug]): Associations =
  Associations(computer: computer, display: display, partial: computer.memory.newPartialGame,
               keepsWrongDay: wrongDayForUnder21 in keptBugs)

proc nameNationalSquads*(computer: Computer; associations: Associations) =
  ## Take over from now on.
  computer.standInFor(visitCountriesAt, proc (computer: Computer; registers: Registers): int32 =
    int32(associations.visitCountries((registers[eax] and 0xFF) == onlyChecks)))
  computer.standInFor(callUpAt, proc (computer: Computer; registers: Registers): int32 =
    associations.readTeams
    associations.callUp(associations.game.readMatches(registers),
                        computer.memory.readText(registers[edx]).decode))
  computer.standInFor(replaceMissingAt, proc (computer: Computer; registers: Registers): int32 =
    associations.readTeams
    associations.replaceMissing(associations.game.readMatches(registers),
                                computer.memory.readText(registers[edx]).decode))
  computer.standInFor(findGatheringAt, stackArguments = 1, standIn = proc (computer: Computer;
      registers: Registers): int32 =
    associations.readCompetitions
    int32(ord(associations.writeGathering(ClubId(registers.readShort(eax)), registers))))
