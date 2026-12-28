## Teams without a manager in a world: whom they ask, and what people answer.

import std/[options, sequtils]
import ../sim/[job_market, joining, teams]
import ../ui/[board_news, display]
import ../world/jobs
import own_people

const
  (annoyance, moreAnnoyance) = (10, 11)
  longestVacancy = 3 ## days that are counted

func listPeople(world: World; team: ClubId; answer: JobAnswer): seq[HumanId] =
  ## Who has said this about the job at a team.
  result = @[]
  for id, desk in world.desks:
    let teams = case answer
      of applied: desk.applications
      of refused: desk.refusals
    if team in teams: result.add id

func note(teams: var seq[ClubId]; team: ClubId) =
  ## Teams are in the order of their numbers.
  if team notin teams: teams.insert(team, teams.countIt(int(it) < int(team)))

proc chooseManager(people: OwnPeople; team: ClubId): Option[ManagerId] =
  ## The best whom a team can get.
  let world = people.world
  let vacancy = Vacancy(team: team, applicants: world.listPeople(team, applied),
                        refusers: world.listPeople(team, refused))
  result = none(ManagerId)
  people.onNewMarket:
    template game: untyped = people.market.game
    let inquiries = Inquiries(
      wasDismissed: proc (id: ManagerId): bool =
        world.managerNotes[id].hasLeftLately(team, game.managers[id].reputation, game.seasonsBegun),
      wouldPlay: proc (player: PlayerId; liking: int): bool =
        people.market.findReluctance(Invitation(player: player, buyer: team, bonus: liking,
                                                countsSettled: true)).isNone)
    result = game.chooseManager(vacancy, inquiries, people.random,
                                overflowingTrust in people.mistakes)

proc askPerson(people: OwnPeople; team: ClubId; id: ManagerId): bool =
  ## Offer the job to a person, who can look at the players as if they were his already.
  let world = people.world
  template manager: untyped = world.game.managers[id]
  let club = manager.club
  manager.club = some(team)
  result = people.display.confirm(world.game.offerJob(team, id))
  manager.club = club
  if not result:
    people.display.tell(world.game.tellRefusal(team))
    world.desks[manager.human.get].refusals.note team

proc askEmployer(people: OwnPeople; team: ClubId; id: ManagerId; player: PlayerId): bool =
  ## Ask a person to let one of the players go, who is to manage another team. The original takes
  ## the answer the wrong way round, and gives no choice if a clause that has been waived lets him.
  template game: untyped = people.world.game
  template member: untyped = game.players[player]
  let keepsSlips = wrongApproach in people.mistakes
  let approach = game.tellApproach(team, id, keepsSlips)
  if member.canLeaveToManage or keepsSlips and managementRelease in member.clauses:
    people.display.tell(approach)
    return true
  let isRefused = people.display.confirm(approach) != keepsSlips
  if not isRefused: return true
  people.display.tell(game.tellRefusedApproach(team, id))
  people.onNewMarket:
    let change = -annoyance - people.random.below(moreAnnoyance)
    people.market.changeMorale(player, change, people.random)
  false

proc isAccepted(people: OwnPeople; team: ClubId; id: ManagerId): bool =
  ## Offer the job to somebody. The computer's managers were chosen because they want it.
  template game: untyped = people.world.game
  let (human, player) = (game.managers[id].human, game.managers[id].player)
  if human.isSome: return people.askPerson(team, id)
  if player.isNone: return true
  let employer = game.players[player.get].club
  if employer.isNone or not game.isLedByHuman(employer.get): return true
  people.askEmployer(team, id, player.get)

proc appoint(people: OwnPeople; team: ClubId; id: ManagerId) =
  ## A manager begins at a team, and leaves the one where he was. If he still plays, he comes as a
  ## player too.
  let world = people.world
  let former = world.game.findPresent(id, team)
  people.display.tell(world.game.tellAppointment(team, id, former,
                                                 directorsOfCountry in people.mistakes))
  if former.isSome:
    world.dismiss(former.get)
    world.plan.waitsForPlayer = true
  world.engage(team, id)
  world.noteStart(team)
  let player = world.game.managers[id].player
  if player.isNone: return
  people.onNewMarket: people.market.bringAlong(player.get, team, people.books, people.random)
  people.showNews

proc lookForManager*(people: OwnPeople; team: ClubId) =
  ## Let a team without a manager ask the best that it can get, if it is the day for that.
  template game: untyped = people.world.game
  if game.looksForManager(team, game.daysPlayed):
    let id = people.chooseManager(team)
    if id.isSome and people.isAccepted(team, id.get): people.appoint(team, id.get)
  template vacancy: untyped = game.clubs[team].daysVacant
  vacancy = min(vacancy + 1, longestVacancy)

proc letPersonApply*(people: OwnPeople; person: ManagerId; team: ClubId) =
  ## Let a person say that they want the job at a team.
  template game: untyped = people.world.game
  if not people.display.confirm(game.askToApply(team, person)): return
  people.display.tell(game.confirmApplication(team, person))
  people.world.desks[game.managers[person].human.get].applications.note team
