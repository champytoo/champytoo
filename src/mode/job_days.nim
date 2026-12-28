## The jobs of managers from day to day: boards part with managers and look for new ones, and the
## people who play say if they want a job.

import std/options
import ../sim/[finances, market, teams]
import ../ui/board_news
import job_office
export job_office

const
  (annoyance, moreAnnoyance) = (10, 11)
  longestCharge = 120
  longestVacancy = 3
  monthsUntilOpinion = 3

proc draw[T](market: JobMarket; rule: proc (random: var Random): T {.gcsafe.}): T =
  ## Follow a rule that needs luck.
  var random = market.readRandom
  result = rule(random)
  market.storeRandom(random)

proc partWithManager(market: JobMarket; team: ClubId; hasResigned: bool) =
  let id = market.game.clubs[team].manager.get
  market.readNames(team, id)
  market.display.tell(market.game.tellParting(team, hasResigned))
  market.noteEnd(team, hasResigned)
  market.dismiss(team)
  let player = market.game.managers[id].player
  if player.isSome: market.release(player.get) # he leaves as a player too
  market.stopGoingOn

proc considerManager(market: JobMarket; team: ClubId) =
  ## The papers write about the managers of countries, but of clubs only people hear that.
  if not market.game.isLedByHuman(team) and not market.game.isNational(team): return
  market.readNames(team, market.game.clubs[team].manager.get)
  market.display.tell(market.game.tellDoubts(team))

proc reviewManager(market: JobMarket; team: ClubId; day: int) =
  ## Let a board decide if it wants to keep its manager.
  let hasResigned = market.draw(proc (random: var Random): bool =
    market.game.wantsToResign(team, random))
  if not market.game.mayBeDiscontent(team, market.overflowsTrust): return
  let mayJudge = market.game.mayJudge(team, market.findOutlook(team))
  let decision = market.draw(proc (random: var Random): Decision =
    market.game.decide(team, day, mayJudge, random))
  case decision
  of keepManager: discard
  of Decision.considerManager: market.considerManager(team)
  of Decision.partWithManager: market.partWithManager(team, hasResigned)

proc chooseManager*(market: JobMarket; team: ClubId): Option[ManagerId] =
  ## The best whom a team can get.
  market.readCandidates
  let vacancy = Vacancy(team: team, applicants: market.listPeople(team, applied),
                        refusers: market.listPeople(team, refused))
  let inquiries = Inquiries(
    wasDismissed: proc (id: ManagerId): bool =
      {.cast(noSideEffect).}: # it only reads
        market.hasLeftLately(id, team),
    wouldPlay: proc (player: PlayerId; liking: int): bool =
      {.cast(noSideEffect).}: # and this only asks
        market.wouldJoin(Invitation(player: player, buyer: team, bonus: liking,
                                    countsSettled: true)))
  # Not with `draw`: its rule would know the inquiries, which know each other, for ever.
  var random = market.readRandom
  result = market.game.chooseManager(vacancy, inquiries, random, market.overflowsTrust)
  market.storeRandom(random)

proc askPerson(market: JobMarket; team: ClubId; id: ManagerId): bool =
  ## Offer the job to a person, who can look at the players as if they were his already.
  let manager = market.game.managers[id]
  market.letVisit(id, team)
  result = market.display.confirm(market.game.offerJob(team, id))
  market.endVisit
  if not result:
    market.display.tell(market.game.tellRefusal(team))
    market.noteAnswer(manager.human.get, team, refused)

proc askEmployer(market: JobMarket; team: ClubId; id: ManagerId; player: PlayerId): bool =
  ## Ask a person to let one of the players go, who is to manage another team. The original takes
  ## the answer the wrong way round, and gives no choice if a clause that has been waived lets him.
  let keepsSlips = market.keepsSlips
  let member = market.game.players[player]
  let approach = market.game.tellApproach(team, id, keepsSlips)
  if member.canLeaveToManage or keepsSlips and managementRelease in member.clauses:
    market.display.tell(approach)
    return true
  let isRefused = market.display.confirm(approach) != keepsSlips
  if not isRefused: return true
  market.display.tell(market.game.tellRefusedApproach(team, id))
  let change = market.draw(proc (random: var Random): int =
    -annoyance - random.below(moreAnnoyance))
  market.changeMorale(player, change)
  false

proc isAccepted(market: JobMarket; team: ClubId; id: ManagerId): bool =
  ## Offer the job to somebody. The computer's managers were chosen because they want it.
  market.readNames(team, id)
  let manager = market.game.managers[id]
  if manager.human.isSome: return market.askPerson(team, id)
  if manager.player.isNone: return true
  market.readNames(manager.player.get)
  let employer = market.game.players[manager.player.get].club
  if employer.isNone or not market.game.isLedByHuman(employer.get): return true
  market.askEmployer(team, id, manager.player.get)

proc appoint(market: JobMarket; team: ClubId; id: ManagerId) =
  ## A manager begins at a team, and leaves the one where he was.
  let former = market.game.findPresent(id, team)
  market.readNames(team, id)
  if former.isSome: market.readNames(former.get, id)
  market.display.tell(market.game.tellAppointment(team, id, former, market.namesDirectors))
  if former.isSome:
    market.dismiss(former.get)
    market.stopGoingOn
  market.engage(team, id)
  let player = market.game.managers[id].player
  if player.isSome: market.bringAlong(player.get, team)

proc lookForManager(market: JobMarket; team: ClubId; day: int) =
  ## Let a team without a manager ask the best that it can get.
  if market.game.looksForManager(team, day):
    let id = market.chooseManager(team)
    if id.isSome and market.isAccepted(team, id.get): market.appoint(team, id.get)
  market.look(team)
  template vacancy: untyped = market.game.clubs[team].daysVacant
  vacancy = min(vacancy + 1, longestVacancy)
  market.store(team)

proc countMonth(market: JobMarket; team: ClubId) =
  market.look(team)
  template club: untyped = market.game.clubs[team]
  club.monthsInCharge = min(club.monthsInCharge + 1, longestCharge)
  market.store(team)

proc decide(market: JobMarket; team: ClubId; day: int) =
  ## Let a team part with its manager, or look for one.
  market.look(team)
  let club {.cursor.} = market.game.clubs[team]
  if club.manager.isSome: market.reviewManager(team, day)
  elif market.game.isPlayed(team) and not club.isReserveTeam: market.lookForManager(team, day)

proc hearOpinion(market: JobMarket; team: ClubId) =
  ## Tell people now and then what the board thinks of them.
  market.look(team)
  let club {.cursor.} = market.game.clubs[team]
  if club.manager.isNone or club.monthsInCharge < monthsUntilOpinion: return
  if not market.game.isLedByHuman(team): return
  market.readFinances(team)
  let finances = market.game.findFinances(team, club.lastMonth.balance)
  market.display.tell(market.game.tellOpinion(team, finances, market.overflowsTrust))

proc passDay*(market: JobMarket) =
  ## Go through all teams, clubs and countries.
  let day = market.game.daysPlayed
  let today = market.game.today.get
  let isEndOfMonth = today.day == monthDays(today.year, today.month)
  for number in 0 ..< market.countTeams:
    let team = ClubId(number)
    market.decide(team, day)
    if isEndOfMonth:
      market.countMonth(team)
      market.hearOpinion(team)

proc askToApply*(market: JobMarket; id: ManagerId; team: ClubId) =
  ## Let a person say that they want the job at a team.
  market.readNames(team, id)
  if not market.display.confirm(market.game.askToApply(team, id)): return
  market.display.tell(market.game.confirmApplication(team, id))
  market.noteAnswer(market.game.managers[id].human.get, team, applied)
