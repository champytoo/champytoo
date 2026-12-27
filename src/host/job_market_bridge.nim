## The jobs of managers, in the place of the original's: each day boards part with managers and look
## for new ones, and the people who play say if they want a job.

import std/options
import ../sim/[boards, career_notes, fixtures, games, job_market, random, tables, teams]
import ../ui/[board_news, display]
import boards_bridge, computer, fixes, fixtures_bridge, guest_memory, job_pause, layout, live_game,
    live_jobs, live_random, live_tables, manager_careers, partial_game, processor, stand_ins

const
  passDayAt* = 0x508E8'u32
  askToApplyAt* = 0x51C2C'u32
  chooseManagerAt* = 0x50E54'u32
  nobody = -1
  askPlayerAt = 0x80EB0'u32
  unlimited = 1 ## the player is asked whatever his contract says
  isWilling = 0
  offerContractAt = 0x8E80C'u32
  (givenContractAt, contractAt, contractSize) = (0xA3BCB8'u32.listed, 0x44'u32, 0x1B)
  transferAt = 0x86FE0'u32
  toManage = 6 ## the kind of a transfer
  releaseAt = 0x88528'u32
  releasedClubAt = 0xA3AF48'u32.listed
  changeMoraleAt = 0x685E8'u32
  (annoyance, moreAnnoyance) = (10, 11)
  isStoppedAt = 0xA44961'u32.listed ## whether the days go by only when the player says so
  longestCharge = 120
  longestVacancy = 3
  monthsUntilOpinion = 3

type JobMarket = ref object
  boards: Boards
  display: Display
  keptBugs: set[Bug]

template computer(market: JobMarket): untyped = market.boards.computer

template memory(market: JobMarket): untyped = market.boards.computer.memory

template partial(market: JobMarket): untyped = market.boards.partial

template game(market: JobMarket): untyped = market.boards.partial.game

proc draw[T](market: JobMarket; rule: proc (random: var Random): T {.gcsafe.}): T =
  ## Follow a rule that needs luck.
  var random = market.memory.readRandom
  result = rule(random)
  market.memory.writeRandom(random)

proc findOutlook(market: JobMarket; team: ClubId): Outlook =
  template game: untyped = market.game
  if game.isNational(team):
    let table = market.memory.readTableOf(game.famous[game.findWayToTournament], team)
    if table.isSome: result.fate = table.get.findLine(team).get.fate
  else:
    let search = FixtureSearch(club: some(team), isFriendly: some(false))
    let found = search.findNext(game.today.get, forward, none(int), game,
                                market.partial.newFixtureReader(market.memory, needsTeams = false))
    result.hasMatches = found.fixture.isSome

proc stopGoingOn(market: JobMarket) = market.memory.write(isStoppedAt, 1'u8)

proc readNames(market: JobMarket; team: ClubId; id: ManagerId) =
  market.partial.refreshWithNames(team)
  market.partial.refreshWithNames(id)

proc release(market: JobMarket; player: PlayerId) =
  ## A manager who also played for his team leaves it as a player too.
  let club = int(market.memory.read(releasedClubAt, int16))
  market.computer.call(releaseAt, {eax: int(player), edx: club})

proc partWithManager(market: JobMarket; team: ClubId; hasResigned: bool) =
  let id = market.game.clubs[team].manager.get
  market.readNames(team, id)
  market.display.tell(market.game.tellParting(team, hasResigned))
  market.computer.noteEnd(team, if hasResigned: resigned else: dismissed)
  market.boards.dismiss(team)
  let player = market.game.managers[id].player
  if player.isSome: market.release(player.get)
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
  if not market.game.mayBeDiscontent(team): return
  let mayJudge = market.game.mayJudge(team, market.findOutlook(team))
  let decision = market.draw(proc (random: var Random): Decision =
    market.game.decide(team, day, mayJudge, random))
  case decision
  of keepManager: discard
  of Decision.considerManager: market.considerManager(team)
  of Decision.partWithManager: market.partWithManager(team, hasResigned)

proc readCandidates(market: JobMarket) =
  ## All managers, with what a board has to know of them.
  let (memory, partial) = (market.memory, market.partial)
  for number in 0 ..< memory.countClubs: partial.refreshGround(ClubId(number))
  for id in memory.listHumans: partial.refresh(id)
  for number in 0 ..< memory.countManagers:
    let id = ManagerId(number)
    partial.refresh(id)
    let player = market.game.managers[id].player
    if player.isSome: partial.refresh(player.get)

proc wouldPlay(market: JobMarket; player: PlayerId; team: ClubId; liking: int): bool =
  let answer = market.computer.call(askPlayerAt, {eax: int(player), edx: int(team), ebx: liking,
                                                  ecx: 0}, 0, unlimited)
  (answer and 0xFF) == isWilling

proc chooseManager(market: JobMarket; team: ClubId): Option[ManagerId] =
  market.readCandidates
  let memory = market.memory
  let vacancy = Vacancy(team: team, applicants: memory.listPeople(team, applied),
                        refusers: memory.listPeople(team, refused))
  let inquiries = Inquiries(
    wasDismissed: proc (id: ManagerId): bool =
      {.cast(noSideEffect).}: # it only reads a file
        market.computer.hasLeftLately(id, market.game.managers[id].reputation,
                                      market.game.seasonsBegun, team),
    wouldPlay: proc (player: PlayerId; liking: int): bool =
      {.cast(noSideEffect).}: # and this only asks
        market.wouldPlay(player, team, liking))
  # Not with `draw`: its rule would know the inquiries, which know each other, for ever.
  var random = memory.readRandom
  result = market.game.chooseManager(vacancy, inquiries, random)
  memory.writeRandom(random)

proc askPerson(market: JobMarket; team: ClubId; id: ManagerId): bool =
  ## Offer the job to a person, who can look at the players as if they were his already.
  let memory = market.memory
  let manager = market.game.managers[id]
  memory.letVisit(id, team)
  result = market.display.confirm(market.game.offerJob(team, id))
  memory.endVisit
  if not result:
    market.display.tell(market.game.tellRefusal(team))
    memory.noteAnswer(manager.human.get, team, refused)

proc askEmployer(market: JobMarket; team: ClubId; id: ManagerId; player: PlayerId): bool =
  ## Ask a person to let one of the players go, who is to manage another team. The original takes
  ## the answer the wrong way round, and gives no choice if a clause that has been waived lets him.
  let keepsSlips = wrongApproach in market.keptBugs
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
  market.computer.call(changeMoraleAt, {eax: int(player), edx: change})
  false

proc isAccepted(market: JobMarket; team: ClubId; id: ManagerId): bool =
  ## Offer the job to somebody. The computer's managers were chosen because they want it.
  market.readNames(team, id)
  let manager = market.game.managers[id]
  if manager.human.isSome: return market.askPerson(team, id)
  if manager.player.isNone: return true
  market.partial.refreshWithNames(manager.player.get)
  let employer = market.game.players[manager.player.get].club
  if employer.isNone or not market.game.isLedByHuman(employer.get): return true
  market.askEmployer(team, id, manager.player.get)

proc bringPlayer(market: JobMarket; team: ClubId; player: PlayerId) =
  ## A new manager who still plays gets a contract as a player too.
  let (computer, memory) = (market.computer, market.memory)
  computer.call(offerContractAt, {eax: int(player), edx: int(team), ebx: 0, ecx: 0}, 0)
  memory.writeBytes(player.placeOf.address + contractAt,
                    memory.readBytes(givenContractAt, contractSize))
  memory.writeBytes(messagePlace, "\0")
  computer.call(transferAt, {eax: int(player), edx: int(team), ebx: toManage, ecx: 0},
                0, 0, 0, nobody, 0, 0, int(messagePlace))

proc appoint(market: JobMarket; team: ClubId; id: ManagerId) =
  ## A manager begins at a team, and leaves the one where he was.
  let former = market.game.findPresent(id, team)
  market.readNames(team, id)
  if former.isSome: market.partial.refreshWithNames(former.get)
  market.display.tell(market.game.tellAppointment(team, id, former,
                                                  directorsOfCountry in market.keptBugs))
  if former.isSome:
    market.boards.dismiss(former.get)
    market.stopGoingOn
  market.boards.engage(team, id)
  market.computer.noteStart(team)
  let player = market.game.managers[id].player
  if player.isSome: market.bringPlayer(team, player.get)

proc lookForManager(market: JobMarket; team: ClubId; day: int) =
  ## Let a team without a manager ask the best that it can get.
  if market.game.looksForManager(team, day):
    let id = market.chooseManager(team)
    if id.isSome and market.isAccepted(team, id.get): market.appoint(team, id.get)
  market.partial.refresh(team)
  template vacancy: untyped = market.game.clubs[team].daysVacant
  vacancy = min(vacancy + 1, longestVacancy)
  market.memory.writeClub(team, market.game.clubs[team])

proc countMonth(market: JobMarket; team: ClubId) =
  market.boards.refreshTeam(team)
  template club: untyped = market.game.clubs[team]
  club.monthsInCharge = min(club.monthsInCharge + 1, longestCharge)
  market.memory.writeClub(team, club)

proc decide(market: JobMarket; team: ClubId; day: int) =
  ## Let a team part with its manager, or look for one.
  market.boards.refreshTeam(team)
  let club = market.game.clubs[team]
  if club.manager.isSome: market.reviewManager(team, day)
  elif market.game.isPlayed(team) and not club.isReserveTeam: market.lookForManager(team, day)

proc hearOpinion(market: JobMarket; team: ClubId) =
  ## Tell people now and then what the board thinks of them.
  market.boards.refreshTeam(team)
  let club = market.game.clubs[team]
  if club.manager.isSome and club.monthsInCharge >= monthsUntilOpinion:
    market.boards.tellOpinion(market.display, team)

proc begin(market: JobMarket; team: ClubId; step: JobStep) =
  market.memory.note(JobPause(team: team, step: step, random: market.memory.readRandom))

proc passDay(market: JobMarket) =
  ## Go through all teams, clubs and countries, or the rest if the computer begins again in between.
  let memory = market.memory
  market.partial.refreshFacts
  let day = memory.readDayCount
  let today = market.game.today.get
  let isEndOfMonth = today.day == monthDays(today.year, today.month)
  let pause = memory.readJobPause.get(JobPause(random: memory.readRandom))
  memory.endVisit
  memory.writeRandom(pause.random)
  for number in int(pause.team) ..< memory.countClubs:
    let team = ClubId(number)
    if team != pause.team or pause.step == decision:
      market.begin(team, decision)
      market.decide(team, day)
      if isEndOfMonth: market.countMonth(team)
    if isEndOfMonth:
      market.begin(team, opinion)
      market.hearOpinion(team)
  memory.forgetJobPause

proc askToApply(market: JobMarket; id: ManagerId; team: ClubId) =
  ## Let a person say that they want the job at a team.
  market.readNames(team, id)
  if not market.display.confirm(market.game.askToApply(team, id)): return
  market.display.tell(market.game.confirmApplication(team, id))
  market.memory.noteAnswer(market.game.managers[id].human.get, team, applied)

proc fillJobs*(computer: Computer; display: Display; boards: Boards; keptBugs: set[Bug]) =
  ## Take over all of this.
  let market = JobMarket(boards: boards, display: display, keptBugs: keptBugs)
  computer.standInFor(passDayAt, proc (computer: Computer; registers: Registers): int32 =
    market.passDay)
  computer.standInFor(chooseManagerAt, proc (computer: Computer; registers: Registers): int32 =
    market.partial.refreshFacts
    let id = market.chooseManager(ClubId(registers.readShort(eax)))
    if id.isSome: int32(id.get) else: nobody)
  computer.standInFor(askToApplyAt, proc (computer: Computer; registers: Registers): int32 =
    market.askToApply(ManagerId(registers.readShort(eax)), ClubId(registers.readShort(edx))))
