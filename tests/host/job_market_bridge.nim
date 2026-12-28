## The jobs of managers, in the place of the original's.

import std/options
import mode/job_days
import original_saves/[addresses, original_memory]
import sim/[bugs, career_notes, fixtures, tables, teams]
import boards_bridge, computer, fixtures_bridge, live_game, live_jobs, live_moves,
    live_random, live_tables, manager_careers, partial_game, processor, stand_ins

const
  passDayAt* = 0x508E8'u32
  askToApplyAt* = 0x51C2C'u32
  chooseManagerAt* = 0x50E54'u32
  nobody = -1
  isStoppedAt = 0xA44961'u32.listed ## whether the days go by only when the player says so

type LiveJobs = ref object of JobMarket
  boards: Boards
  live: LiveMarket ## for those managers who still play
  visitor: Option[tuple[id: ManagerId, club: Option[ClubId]]]
    ## who looks at a team that is not his, and where he really is

template computer(market: LiveJobs): untyped = market.boards.computer

template memory(market: LiveJobs): untyped = market.boards.computer.memory

template partial(market: LiveJobs): untyped = market.boards.partial

method game(market: LiveJobs): var Game = market.boards.partial.game

method countTeams(market: LiveJobs): int = market.memory.countClubs

method readRandom(market: LiveJobs): Random = market.memory.readRandom

method storeRandom(market: LiveJobs; random: Random) = market.memory.writeRandom(random)

method look(market: LiveJobs; team: ClubId) = market.boards.refreshTeam(team)

method store(market: LiveJobs; team: ClubId) =
  market.memory.writeClub(team, market.game.clubs[team])

method readNames(market: LiveJobs; team: ClubId; id: ManagerId) =
  market.partial.refreshWithNames(team)
  market.partial.refreshWithNames(id)

method readNames(market: LiveJobs; player: PlayerId) = market.partial.refreshWithNames(player)

method readCandidates(market: LiveJobs) =
  let (memory, partial) = (market.memory, market.partial)
  for number in 0 ..< memory.countClubs: partial.refreshGround(ClubId(number))
  for id in memory.listHumans: partial.refresh(id)
  for number in 0 ..< memory.countManagers:
    let id = ManagerId(number)
    partial.refresh(id)
    let player = market.game.managers[id].player
    if player.isSome: partial.refresh(player.get)

method findOutlook(market: LiveJobs; team: ClubId): Outlook =
  template game: untyped = market.game
  result = Outlook()
  if game.isNational(team):
    let table = market.memory.readTableOf(game.famous[game.findWayToTournament], team)
    if table.isSome: result.fate = table.get.findLine(team).get.fate
  else:
    let search = FixtureSearch(club: some(team), isFriendly: some(false))
    let found = search.findNext(game.today.get, forward, none(int), game,
                                market.partial.newFixtureReader(market.memory, needsTeams = false))
    result.hasMatches = found.fixture.isSome

method readFinances(market: LiveJobs; club: ClubId) =
  market.partial.refreshWithNames(club)
  market.partial.refreshDivisions(club)

method noteEnd(market: LiveJobs; team: ClubId; hasResigned: bool) =
  market.computer.noteEnd(team, hasResigned)

method dismiss(market: LiveJobs; team: ClubId) = market.boards.dismiss(team)

method engage(market: LiveJobs; team: ClubId; id: ManagerId) =
  market.boards.engage(team, id)
  market.computer.noteStart(team)

method hasLeftLately(market: LiveJobs; id: ManagerId; team: ClubId): bool =
  market.computer.readCareer(id).hasLeftLately(team, market.game.managers[id].reputation,
                                               market.game.seasonsBegun)

method listPeople(market: LiveJobs; team: ClubId; answer: JobAnswer): seq[HumanId] =
  market.memory.listPeople(team, answer)

method noteAnswer(market: LiveJobs; person: HumanId; team: ClubId; answer: JobAnswer) =
  market.memory.noteAnswer(person, team, answer)

proc move(memory: OriginalMemory; id: ManagerId; club: Option[ClubId]): Option[ClubId] =
  ## Write down that a manager is at a club. Returns where he was.
  var manager = memory.readManager(id)
  result = manager.club
  manager.club = club
  memory.writeManager(id, manager)

method letVisit(market: LiveJobs; id: ManagerId; team: ClubId) =
  market.visitor = some((id, market.memory.move(id, some(team))))

method endVisit(market: LiveJobs) =
  if market.visitor.isNone: return
  let (id, club) = market.visitor.get
  discard market.memory.move(id, club)
  market.visitor = none(typeof(market.visitor.get))

method wouldJoin(market: LiveJobs; invitation: Invitation): bool =
  market.live.wouldJoin(invitation)

method bringAlong(market: LiveJobs; player: PlayerId; club: ClubId) =
  market.live.bringAlong(player, club)

method release(market: LiveJobs; player: PlayerId) = market.live.release(player)

method changeMorale(market: LiveJobs; player: PlayerId; by: int) =
  market.live.changeMorale(player, by)

method stopGoingOn(market: LiveJobs) = market.memory.write(isStoppedAt, 1'u8)

proc fillJobs*(live: LiveMarket; display: Display; boards: Boards; keptBugs: set[Bug]) =
  ## Take over all of this.
  let computer = live.computer
  let market = LiveJobs(boards: boards, live: live, display: display,
                        keepsSlips: wrongApproach in keptBugs,
                        namesDirectors: directorsOfCountry in keptBugs,
                        overflowsTrust: overflowingTrust in keptBugs)
  computer.standInFor(passDayAt, proc (computer: Computer; registers: Registers) =
    market.partial.refreshFacts
    market.passDay)
  computer.standInFor(chooseManagerAt, proc (computer: Computer; registers: Registers): int32 =
    market.partial.refreshFacts
    let id = market.chooseManager(ClubId(registers.readShort(eax)))
    if id.isSome: int32(id.get) else: nobody)
  computer.standInFor(askToApplyAt, proc (computer: Computer; registers: Registers) =
    market.askToApply(ManagerId(registers.readShort(eax)), ClubId(registers.readShort(edx))))
