## Where the port plays a match: in the memory of the original, some of whose rules still count.

import std/[options, sets]
from ../sim/availability import Notice
import ../sim/[contests, habits, injuring]
import computer, guest_memory, injuries_bridge, live_game, live_match, live_permits,
    live_random, partial_game

type MatchStage* = ref object of Stage
  ## The original around a match: its memory, and the rules that are still its own.
  computer*: Computer
  partial: PartialGame
  permits: Permits

proc attach*(stage: MatchStage; computer: Computer) =
  ## Play in this computer's memory.
  stage.computer = computer
  stage.partial = computer.memory.newPartialGame
  stage.permits = computer.memory.newPermits

iterator squadOf(contest: Contest; side: MatchSide): PlayerId =
  ## Everybody whom the match can change.
  for member in contest.clubOf(side).squad:
    if member.isSome: yield member.get

proc read*(stage: MatchStage; contest: var Contest) =
  ## Get to know the match with all that its rules look at, or what the original has changed of it.
  let memory = stage.computer.memory
  contest.match = memory.readMatch
  memory.exchangeSkills(contest, isWriting = false)
  contest.random = memory.readRandom
  swap(stage.partial.game, contest.game)
  stage.partial.refreshFacts
  stage.partial.refresh(contest.match.competition.get)
  stage.partial.refreshGround(contest.match.venue)
  for team in contest.match.teams:
    stage.partial.refreshTeam(team.club.get)
    stage.partial.refreshDivisions(team.club.get)
    stage.partial.refreshGround(team.club.get)
    for appearance in team.appearances:
      if appearance.wearer.isSome: stage.partial.refresh(appearance.wearer.get)
  swap(stage.partial.game, contest.game)

func listWearers*(contest: Contest): seq[PlayerId] =
  ## Everybody who wore a shirt in the match.
  for team in contest.match.teams:
    for shirt in 1 .. contest.lastShirt:
      let wearer = team.appearances[shirt].wearer
      if wearer.isSome: result.add wearer.get

proc readNames*(stage: MatchStage; contest: var Contest) =
  ## Get to know what both teams and everybody in them are called. The rules do not need it.
  let memory = stage.computer.memory
  for side in MatchSide:
    contest.clubOf(side).shortName = memory.readClub(contest.team(side).club.get).shortName
    for shirt in 1 .. contest.lastShirt:
      if contest.clubOf(side).shirts[shirt].wearer.isNone: continue
      let player = memory.readPlayer(contest.clubOf(side).shirts[shirt].wearer.get)
      contest.wearerOf(side, shirt).firstName = player.firstName
      contest.wearerOf(side, shirt).secondName = player.secondName

proc readEmployers*(stage: MatchStage; contest: var Contest) =
  ## Get to know the clubs that everybody in both squads belongs to, with their managers.
  swap(stage.partial.game, contest.game)
  var known: HashSet[ClubId]
  for team in contest.match.teams:
    let squad = stage.partial.game.clubs[team.club.get].squad # a copy, as the list may move
    for member in squad:
      if member.isNone: continue
      let club = stage.partial.game.players[member.get].club
      if club.isSome and club != team.club and not known.containsOrIncl(club.get):
        stage.partial.refreshLedClub(club.get)
  swap(stage.partial.game, contest.game)

proc readPlayers*(stage: MatchStage; contest: var Contest; players: openArray[PlayerId]) =
  ## Get to know these players too, with the managers of their clubs.
  swap(stage.partial.game, contest.game)
  for id in players:
    stage.partial.refresh(id)
    let club = stage.partial.game.players[id].club
    if club.isSome:
      stage.partial.refresh(club.get)
      stage.partial.refreshLeader(club.get)
  swap(stage.partial.game, contest.game)

proc write*(stage: MatchStage; contest: var Contest) =
  ## Show the original how the match stands.
  let memory = stage.computer.memory
  memory.writeMatch(contest.match)
  memory.writeClock(contest.match)
  memory.exchangeSkills(contest, isWriting = true)
  memory.writeRandom(contest.random)
  for side in MatchSide:
    memory.writeClub(contest.team(side).club.get, contest.clubOf(side))
    for id in contest.squadOf(side): memory.writePlayer(id, contest.game.players[id])

proc rememberIn*(contest: Contest; computer: Computer) =
  ## Keep all that the course of the match may change, as a game that is saved meanwhile begins it
  ## again.
  var places = matchPlaces & (address: stateAt, size: sizeof(uint32))
  for side in MatchSide:
    places.add contest.team(side).club.get.placeOf
    for id in contest.squadOf(side): places.add id.placeOf
  for (address, size) in places:
    computer.restart.get.memory.add (address, computer.memory.readBytes(address, size))

method isWithCountry*(stage: MatchStage; contest: Contest; player: PlayerId): bool {.gcsafe.} =
  stage.permits.isAwayWithCountry(player)

method findCupBar*(stage: MatchStage; contest: Contest; side: MatchSide;
                   player: PlayerId): Option[Notice] {.gcsafe.} =
  stage.permits.findCupBar(player, contest.team(side).club.get, contest.match.competition.get)

method notePlace*(stage: MatchStage; contest: var Contest; player: PlayerId; place: int) {.
    gcsafe.} =
  var habits = stage.computer.memory.readHabits(player)
  habits.notePlace(place)
  stage.computer.memory.writeHabits(player, habits)

method injure*(stage: MatchStage; contest: var Contest; player: PlayerId; isHead: bool) {.gcsafe.} =
  ## Whoever becomes as good as an injured player was may play in the same match.
  let memory = stage.computer.memory
  memory.writePlayer(player, contest.game.players[player])
  memory.writeRandom(contest.random)
  let area = if isHead: upperHalf else: lowerHalf
  let exchange = memory.injure(stage.partial, player, Accident(area: area, isInMatch: true))
  memory.refresh(player, contest.game.players[player])
  contest.random = memory.readRandom
  if exchange.isNone: return
  for side in MatchSide:
    for id in contest.squadOf(side):
      if id == exchange.get.player: contest.game.players[id].ability = exchange.get.ability
