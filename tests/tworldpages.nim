## What people decide on pages about managers and players of a world, against that in the hosted
## game: the same pages, and the same game afterwards.

import std/[options, sequtils]
import host/[manager_career_bridge, original_backstage, processor]
import mode/backstage
import offices/[doors, own_backstage, own_people, person_doors, team_pages]
import original_saves/original_memory
import sim/[games, squads]
import countries, states, suites, world_days
from ui/player import PlayerAction

const
  someManagers = 97
  unusedRange = 5
  teams = [ClubId(100), ClubId(700), ClubId(400)]

type Meeting = object
  ## A day of several people who play.
  days: WorldDays
  doors: Doors
  hosted: Backstage
  own: OwnBackstage

proc newMeeting(prepare: proc (memory: OriginalMemory) = nil): Meeting =
  let days = newWorldDays(severalManagers.makePath, prepare)
  let doors = newDoors()
  doors.connect(newPeople(days.world, days.display))
  Meeting(days: days, doors: doors, hosted: days.hosted.newBackstage,
          own: days.world.newBackstage(days.display, doors))

proc showCareers(meeting: Meeting) =
  ## Look at some managers, and at all persons.
  let game = meeting.days.world.game
  var managers = game.humans.items.mapIt(it.manager)
  for number in countup(0, game.managers.len - 1, someManagers): managers.add ManagerId(number)
  for manager in managers:
    let id = manager
    meeting.days.compareStep("manager " & $int(id), showCareerAt,
                             proc () = meeting.own.showManager(id), @[(eax, int(id))],
                             some(int(id)))

proc apply(meeting: Meeting; team: ClubId; seed: int) =
  ## Let somebody ask a team for a job, or change their mind.
  meeting.days.compareStep("an application, " & $seed,
                           proc () = meeting.hosted.open(applicationTo, team),
                           proc () = meeting.own.open(applicationTo, team), some(seed))

proc bid(meeting: Meeting; player: PlayerId; seed: int) =
  ## Let somebody make an offer for a player, whose club may be led by a person too. The original
  ## draws a number that it does not use whenever a team is to be chosen.
  let world = meeting.days.world
  meeting.days.compareStep("an offer, " & $seed, proc () = meeting.hosted.open(buy, player),
                           proc () =
                             discard world.random.below(unusedRange)
                             meeting.own.open(buy, player), some(seed))

proc callUp(meeting: Meeting; player: PlayerId; seed: int) =
  ## Let the person who leads the country of a player decide about him.
  meeting.days.compareStep("a call, " & $seed, proc () = meeting.hosted.open(callUp, player),
                           proc () = meeting.own.open(callUp, player), some(seed))

proc manage(meeting: Meeting; player: PlayerId; seed: int) =
  ## Let somebody decide about a player of theirs.
  meeting.days.compareStep("an own player, " & $seed,
                           proc () = meeting.hosted.open(manage, player),
                           proc () = meeting.own.open(manage, player), some(seed))

func listOwnPlayers(world: World): seq[PlayerId] =
  ## Everybody whom a person leads.
  result = @[]
  for person in world.game.humans.items:
    result.add toSeq(world.game.clubs[world.game.managers[person.manager].club.get].squadPlayers)

suite "the pages of a world about managers and deals":
  test "show what managers have done":
    let meeting = newMeeting()
    meeting.showCareers
    meeting.days.close

  test "take applications for jobs":
    let meeting = newMeeting()
    let world = meeting.days.world
    for seed in 1 .. 30: meeting.apply(teams[seed mod teams.len], seed) # some ask twice
    check world.desks.items.anyIt(it.applications.len == teams.len) # in the order of the teams
    meeting.days.close

  test "let somebody call up players for a country":
    let meeting = newMeeting(leadCountry)
    let world = meeting.days.world
    let members = world.game.listGoodOnes
    for seed in 1 .. 12: meeting.callUp(members[seed], seed)
    check world.game.clubs[world.game.findCountry].squadSize > 2
    meeting.days.close

  test "let somebody make an offer for a player":
    let meeting = newMeeting()
    let world = meeting.days.world
    let ownPlayers = world.listOwnPlayers
    for seed in 1 .. 12:
      meeting.bid(PlayerId(137 * seed), seed)
      meeting.bid(ownPlayers[3 * seed], seed)
    check world.deals.len > 2
    meeting.days.close

  test "let somebody decide about an own player":
    let meeting = newMeeting()
    let world = meeting.days.world
    let ownPlayers = world.listOwnPlayers
    let before = ownPlayers.mapIt(world.game.players[it].transferStatus)
    for seed in 1 .. 16: meeting.manage(ownPlayers[3 * seed], seed)
    check ownPlayers.mapIt(world.game.players[it].transferStatus) != before
    meeting.days.close
