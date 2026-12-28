## The jobs of managers in a world.

import std/[options, sequtils]
import ../mode/job_days
import ../sim/[fixtures, tables, teams]
import ../world/[bookkeeping, jobs]
import own_people

type OwnJobs = ref object of JobMarket
  people: OwnPeople
  visitor: Option[tuple[id: ManagerId, club: Option[ClubId]]]
    ## who looks at a team that is not his, and where he really is

template world(jobs: OwnJobs): World = jobs.people.world

method game(jobs: OwnJobs): var Game = jobs.world.game

method countTeams(jobs: OwnJobs): int = jobs.world.game.clubs.len

method readRandom(jobs: OwnJobs): Random = jobs.world.random

method storeRandom(jobs: OwnJobs; random: Random) = jobs.world.random = random

method look(jobs: OwnJobs; team: ClubId) = discard ## Everything is where it belongs.

method store(jobs: OwnJobs; team: ClubId) = discard

method readNames(jobs: OwnJobs; team: ClubId; id: ManagerId) = discard

method readNames(jobs: OwnJobs; player: PlayerId) = discard

method readCandidates(jobs: OwnJobs) =
  jobs.people.onNewMarket: discard

method findOutlook(jobs: OwnJobs; team: ClubId): Outlook =
  let world = jobs.world
  result = Outlook()
  if world.game.isNational(team):
    let campaign {.cursor.} = world.campaigns[world.game.famous[world.game.findWayToTournament]]
    let place = campaign.findPlace(team)
    if place.isSome: result.fate = campaign.tables[place.get.group].lines[place.get.place].fate
  else:
    let search = FixtureSearch(club: some(team), isFriendly: some(false))
    let found = search.findNext(world.game.today.get, forward, none(int), world.game,
                                world.fixturesOn)
    result.hasMatches = found.fixture.isSome

method readFinances(jobs: OwnJobs; club: ClubId) = discard

method noteEnd(jobs: OwnJobs; team: ClubId; change: range[resigned .. dismissed]) =
  jobs.world.noteEnd(team, change)

method dismiss(jobs: OwnJobs; team: ClubId) = jobs.world.dismiss(team)

method engage(jobs: OwnJobs; team: ClubId; id: ManagerId) =
  jobs.world.engage(team, id)
  jobs.world.noteStart(team)

method hasLeftLately(jobs: OwnJobs; id: ManagerId; team: ClubId): bool =
  let game {.cursor.} = jobs.world.game
  jobs.world.managerNotes[id].hasLeftLately(team, game.managers[id].reputation, game.seasonsBegun)

method listPeople(jobs: OwnJobs; team: ClubId; answer: JobAnswer): seq[HumanId] =
  result = @[]
  for id, desk in jobs.world.desks:
    let teams = case answer
      of applied: desk.applications
      of refused: desk.refusals
    if team in teams: result.add id

func note(teams: var seq[ClubId]; team: ClubId) =
  ## Teams are in the order of their numbers.
  if team notin teams: teams.insert(team, teams.countIt(int(it) < int(team)))

method noteAnswer(jobs: OwnJobs; person: HumanId; team: ClubId; answer: JobAnswer) =
  case answer
  of applied: jobs.world.desks[person].applications.note team
  of refused: jobs.world.desks[person].refusals.note team

method letVisit(jobs: OwnJobs; id: ManagerId; team: ClubId) =
  template club: untyped = jobs.world.game.managers[id].club
  jobs.visitor = some((id, club))
  club = some(team)

method endVisit(jobs: OwnJobs) =
  if jobs.visitor.isNone: return
  let (id, club) = jobs.visitor.get
  jobs.world.game.managers[id].club = club
  jobs.visitor = default(typeof(jobs.visitor))

method wouldJoin(jobs: OwnJobs; invitation: Invitation): bool =
  let people = jobs.people
  people.onMarket: result = people.market.findReluctance(invitation).isNone

method bringAlong(jobs: OwnJobs; player: PlayerId; club: ClubId) =
  let people = jobs.people
  people.onNewMarket: people.market.bringAlong(player, club, people.books, people.random)
  people.showNews

method release(jobs: OwnJobs; player: PlayerId) =
  let people = jobs.people
  people.onNewMarket:
    people.market.release(player, people.market.game.freeTransfer.get, people.books)
  people.showNews

method changeMorale(jobs: OwnJobs; player: PlayerId; by: int) =
  let people = jobs.people
  people.onNewMarket: people.market.changeMorale(player, by, people.random)

method stopGoingOn(jobs: OwnJobs) = jobs.world.plan.waitsForPlayer = true

proc newJobs*(people: OwnPeople): JobMarket =
  OwnJobs(people: people, display: people.display, keepsSlips: wrongApproach in people.mistakes,
          namesDirectors: directorsOfCountry in people.mistakes,
          overflowsTrust: overflowingTrust in people.mistakes)

proc letPersonApply*(people: OwnPeople; person: ManagerId; team: ClubId) =
  ## Let a person say that they want the job at a team.
  people.newJobs.askToApply(person, team)

proc letBoardsDecide*(people: OwnPeople) =
  ## Let the boards of all teams think about their managers.
  people.newJobs.passDay
