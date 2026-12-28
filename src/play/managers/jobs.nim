## The jobs of managers in a world from day to day: boards part with managers, or tell them what
## they think of them.

import std/options
import ../../sim/teams
import ../../sim/clubs/finances
import ../../sim/competitions/[fixtures, tables]
import ../../sim/managers/[boards, job_market]
import ../../ui/[board_news, display]
import ../../world/[bookkeeping, jobs]
import ../days/everybody
import vacancies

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
  template club: untyped = game.clubs[team]
  if club.manager.isNone or club.monthsInCharge < monthsUntilOpinion: return
  if not game.isLedByHuman(team): return
  let finances = game.findFinances(team, club.lastMonth.balance)
  people.display.tell(game.tellOpinion(team, finances, overflowingTrust in people.kept))

proc letBoardsDecide*(people: People) =
  ## Let the boards of all teams, clubs and countries, think about their managers.
  template game: untyped = people.world.game
  let today = game.today.get
  for id in game.clubs.ids:
    template club: untyped = game.clubs[id]
    if club.manager.isSome: people.reviewManager(id)
    elif game.isPlayed(id) and not club.isReserveTeam: people.lookForManager(id)
    if today.day == monthDays(today.year, today.month):
      club.monthsInCharge = min(club.monthsInCharge + 1, longestCharge)
      people.hearOpinion(id)
