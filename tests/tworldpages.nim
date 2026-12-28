## What people decide on pages about managers and players of a world, against that in the original:
## the same pages, and the same game afterwards.

import std/[options, sequtils]
import host/[manager_career_bridge, processor]
import play/teams/opened_pages
import original_saves/original_memory
import sim/[games, teams]
import sim/teams/squads
import ui/[player, squad]
import countries, known_runs, pairs, states, suites, visits, walks, world_days
from world/worlds import World

const
  someManagers = 97
  mostJobs = 2 ## that are asked for
  mostTries = 10 ## to ask for each

proc newMeeting(prepare: proc (memory: OriginalMemory) = nil): TeamVisit =
  ## A day of several people who play.
  newTeamVisit(severalManagers, prepare)

proc showCareers(meeting: TeamVisit) =
  ## Look at some managers, and at all persons.
  let (game, teamPages) = (meeting.world.game, meeting.parts.teamPages)
  var managers = game.humans.items.mapIt(it.manager)
  for number in countup(0, game.managers.len - 1, someManagers): managers.add ManagerId(number)
  for manager in managers:
    let id = manager
    meeting.days.compareStep("manager " & $int(id), showCareerAt,
                             proc () = teamPages.showManager(id), @[(eax, int(id))],
                             some(int(id)))

proc apply(meeting: TeamVisit; team: ClubId; seed: int) =
  ## Let somebody ask a team for a job, or change their mind.
  let where = "an application, " & $seed
  meeting.openSquad(team, where, proc (pages: Pair) =
    pages.walkAndLeave(ord(applyButton), seed, where))
  meeting.compareGames(where)

proc decide(meeting: TeamVisit; player: PlayerId; action: PlayerAction; seed: int) =
  ## Let somebody do something with a player.
  let where = $action & ", " & $seed
  meeting.openPlayer(player, where, proc (pages: Pair) =
    pages.walkAndLeave(ord(action), seed, where))
  meeting.compareGames(where)

func listVacant(game: Game): seq[ClubId] =
  ## The first teams without a manager.
  result = @[]
  for id, club in game.clubs:
    if game.isPlayed(id) and club.manager.isNone and not club.isReserveTeam:
      result.add id
      if result.len == mostJobs: return

func listOwnPlayers(world: World): seq[PlayerId] =
  ## Everybody whom a person leads.
  result = @[]
  for person in world.game.humans.items:
    result.add toSeq(world.game.clubs[world.game.managers[person.manager].club.get].squadPlayers)

suite "the pages of a world about managers and deals":
  comparedTest "show what managers have done":
    let meeting = newMeeting()
    meeting.showCareers
    meeting.close

  comparedTest "take applications for jobs":
    let meeting = newMeeting()
    let teams = meeting.game.listVacant
    for i, team in teams:
      for seed in 1 .. mostTries: meeting.apply(team, i * mostTries + seed) # some ask twice
    # They ask in the order of the teams.
    check meeting.world.desks.items.anyIt(it.applications.len == teams.len)
    meeting.close

  comparedTest "let somebody call up players for a country":
    let meeting = newMeeting(leadCountry)
    let members = meeting.world.game.listGoodOnes
    for seed in 1 .. 8: meeting.decide(members[seed], callUp, seed)
    check meeting.game.clubs[meeting.game.findCountry].squadSize > 2
    meeting.close

  comparedTest "let somebody make an offer for a player":
    let meeting = newMeeting()
    let ownPlayers = meeting.world.listOwnPlayers
    for seed in 1 .. 6:
      meeting.decide(PlayerId(137 * seed), buy, seed)
      meeting.decide(ownPlayers[3 * seed], buy, seed)
    check meeting.world.deals.len > 2
    meeting.close

  comparedTest "let somebody decide about an own player":
    let meeting = newMeeting()
    let ownPlayers = meeting.world.listOwnPlayers
    let before = ownPlayers.mapIt(meeting.game.players[it].transferStatus)
    for seed in 1 .. 16: meeting.decide(ownPlayers[3 * seed], manage, seed)
    check ownPlayers.mapIt(meeting.game.players[it].transferStatus) != before
    meeting.close
