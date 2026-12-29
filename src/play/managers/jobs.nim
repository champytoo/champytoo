## The jobs of managers: boards part with them, teams look for new ones, and people resign.

import std/[options, sequtils]
import ../../sim/teams
import ../../sim/clubs/finances
import ../../sim/competitions/[fixtures, tables]
import ../../sim/managers/[boards, job_market]
import ../../sim/transfers/joining
import ../../ui/[board_news, display, languages, names]
import ../../world/[bookkeeping, jobs, worlds]
import ../days/everybody
import ../menus/menus

# --- Vacancies ---
# Teams without a manager in a world: whom they ask, and what people answer.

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

proc chooseManager(people: People; team: ClubId): Option[ManagerId] =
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
    result = game.chooseManager(vacancy, inquiries, people.random, people.kept)

proc askPerson(people: People; team: ClubId; id: ManagerId): bool =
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

proc askEmployer(people: People; team: ClubId; id: ManagerId; player: PlayerId): bool =
  ## Ask a person to let one of the players go, who is to manage another team. The original takes
  ## the answer the wrong way round, and gives no choice if a clause that has been waived lets him.
  template game: untyped = people.world.game
  template member: untyped = people.world.game.players[player]
  let keepsSlips = wrongApproach in people.kept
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

proc isAccepted(people: People; team: ClubId; id: ManagerId): bool =
  ## Offer the job to somebody. The computer's managers were chosen because they want it.
  template game: untyped = people.world.game
  let (human, player) = (game.managers[id].human, game.managers[id].player)
  if human.isSome: return people.askPerson(team, id)
  if player.isNone: return true
  let employer = game.players[player.get].club
  if employer.isNone or not game.isLedByHuman(employer.get): return true
  people.askEmployer(team, id, player.get)

proc appoint(people: People; team: ClubId; id: ManagerId) =
  ## A manager begins at a team, and leaves the one where he was. If he still plays, he comes as a
  ## player too.
  let world = people.world
  let former = world.game.findPresent(id, team)
  people.display.tell(world.game.tellAppointment(team, id, former,
                                                 directorsOfCountry in people.kept))
  if former.isSome:
    world.dismiss(former.get)
    world.plan.waitsForPlayer = true
  world.engage(team, id)
  world.noteStart(team)
  let player = world.game.managers[id].player
  if player.isNone: return
  people.onNewMarket: people.market.bringAlong(player.get, team, people.books, people.random)
  people.showNews

proc lookForManager(people: People; team: ClubId) =
  ## Let a team without a manager ask the best that it can get, if it is the day for that.
  template game: untyped = people.world.game
  if game.looksForManager(team, game.daysPlayed):
    let id = people.chooseManager(team)
    if id.isSome and people.isAccepted(team, id.get): people.appoint(team, id.get)
  template vacancy: untyped = people.world.game.clubs[team].daysVacant
  vacancy = min(vacancy + 1, longestVacancy)

proc letPersonApply*(people: People; person: ManagerId; team: ClubId) =
  ## Let a person say that they want the job at a team.
  template game: untyped = people.world.game
  if not people.display.confirm(game.askToApply(team, person)): return
  people.display.tell(game.confirmApplication(team, person))
  people.world.desks[game.managers[person].human.get].applications.note team

# --- Jobs ---
# The jobs of managers in a world from day to day: boards part with managers, or tell them what
# they think of them.

const
  longestCharge = 120 ## months that are counted
  monthsUntilOpinion = 3

func findOutlook(world: World; team: ClubId): Outlook =
  ## What the board of a team may still hope for.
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

proc sendAway(people: People; team: ClubId; hasResigned: bool) =
  ## Let the manager of a team go. If he still plays, he leaves as a player too.
  let world = people.world
  let player = world.game.managers[world.game.clubs[team].manager.get].player
  people.display.tell(world.game.tellParting(team, hasResigned))
  world.noteEnd(team, hasResigned)
  world.dismiss(team)
  if player.isSome:
    people.onNewMarket:
      people.market.release(player.get, people.market.game.freeTransfer.get, people.books)
    people.showNews
  world.plan.waitsForPlayer = true

proc voiceDoubts(people: People; team: ClubId) =
  ## The papers write about the managers of countries, but of clubs only people hear that.
  template game: untyped = people.world.game
  if game.isLedByHuman(team) or game.isNational(team): people.display.tell(game.tellDoubts(team))

proc reviewManager(people: People; team: ClubId) =
  ## Let a board decide if it wants to keep its manager.
  let world = people.world
  let hasResigned = world.game.wantsToResign(team, world.random)
  if not world.game.mayBeDiscontent(team, overflowingTrust in people.kept): return
  let mayJudge = world.game.mayJudge(team, world.findOutlook(team))
  case world.game.decide(team, world.game.daysPlayed, mayJudge, world.random)
  of keepManager: discard
  of considerManager: people.voiceDoubts(team)
  of partWithManager: people.sendAway(team, hasResigned)

proc hearOpinion(people: People; team: ClubId) =
  ## Tell people now and then what the board thinks of them.
  template game: untyped = people.world.game
  template club: untyped = people.world.game.clubs[team]
  if club.manager.isNone or club.monthsInCharge < monthsUntilOpinion: return
  if not game.isLedByHuman(team): return
  let finances = game.findFinances(team, club.lastMonth.balance)
  people.display.tell(game.tellOpinion(team, finances, overflowingTrust in people.kept))

proc letBoardsDecide*(people: People) =
  ## Let the boards of all teams, clubs and countries, think about their managers.
  template game: untyped = people.world.game
  let today = game.today.get
  for id in game.clubs.ids:
    template club: untyped = people.world.game.clubs[id]
    if club.manager.isSome: people.reviewManager(id)
    elif game.isPlayed(id) and not club.isReserveTeam: people.lookForManager(id)
    if today.day == monthDays(today.year, today.month):
      club.monthsInCharge = min(club.monthsInCharge + 1, longestCharge)
      people.hearOpinion(id)

# --- Resignation ---
# Let a person give up the job at a team.

func tellResignation(team: ClubId; club: Club; manager: Manager): Message =
  let name = manager.fullName
  Message(team: team, title: tr("{manager} Resigns", manager = name),
          text: tr("{manager} has resigned as manager of {team}.", manager = name,
                   team = club.englishLongName) & " " &
                tr("{team} are now looking for a new manager.", team = club.englishShortName))

proc resign*(menus: Menus; team: ClubId; isRetiring = false) =
  ## Let the manager of a team leave it. Unless they retire, they are asked whether they mean it.
  template game: untyped = menus.game
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get]
  if isRetiring or menus.display.confirm(Message(team: team, title: manager.fullName,
      text: tr("Resign from your position as manager of {team} ?", team = club.englishLongName))):
    menus.display.tell(if isRetiring: game.tellRetirement(team)
                       else: tellResignation(team, club, manager))
    menus.world.resign(team)
