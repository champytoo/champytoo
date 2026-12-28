## What the menus lead to, straight from the world.

import ../mode/[awards as awards_pages, best_players as player_pages, front_office, team_choice,
                transfers as transfer_pages]
from ../mode/game_shelf import SavedGameError
import ../sim/[boards, finances, manager_tables, new_managers, team_kinds, teams]
import ../ui/[board_news, display, notices]
import ../world/[game_store, guests, jobs, news, season_awards, season_records, worlds]
import doors

type OwnFrontOffice = ref object of FrontOffice
  world: World
  store: GameStore
  doors: Doors
  beforeMenu: proc () {.gcsafe.}

proc newFrontOffice*(world: World; store: GameStore; display: Display; doors: Doors;
                     beforeMenu: proc () {.gcsafe.} = nil): FrontOffice =
  ## `beforeMenu` is done each time that the main menu opens, also after a page.
  OwnFrontOffice(world: world, store: store, display: display, doors: doors,
                 beforeMenu: beforeMenu, hasChoices: true)

method readGame(office: OwnFrontOffice): Game = office.world.game

method untilRecalled(office: OwnFrontOffice; action: proc () {.gcsafe.}) =
  office.doors.untilBack(action)

method clearDesk(office: OwnFrontOffice) =
  office.world.sendGuestsAway
  office.world.game.offeredClub = none(ClubId)
  if office.beforeMenu != nil: office.beforeMenu()

method noteTurn(office: OwnFrontOffice) = office.world.game.lastTurn = office.world.game.today

proc choose(office: OwnFrontOffice; request: TeamRequest): TeamChoice =
  office.display.chooseTeam(office.world.game, request)

method chooseTeam(office: OwnFrontOffice; kind: var TeamKind): Option[ClubId] =
  let choice = office.choose(TeamRequest(kind: kind))
  kind = choice.kind
  choice.team

method chooseVacantTeam(office: OwnFrontOffice; number: int): Option[ClubId] =
  office.choose(office.world.game.requestVacantTeam(number)).team

method open(office: OwnFrontOffice; page: OfficePage) =
  let world = office.world
  case page
  of monthlyAwardsPage: office.display.showMonthlyAwards(world.game, world.trophies.months)
  of annualAwardsPage: office.display.showAnnualAwards(world.game, world.listSeasonAwards)
  of transfersPage: office.showTransferMenu

method readTransfers(office: OwnFrontOffice): seq[Transfer] = office.world.transfers

method openSearch(office: OwnFrontOffice; team: ClubId; isShortlist: bool) =
  office.doors.openSearch(team, isShortlist)

method openSquad(office: OwnFrontOffice; team: ClubId) = office.doors.openSquad(team)

method openBoard(office: OwnFrontOffice; team: ClubId) =
  template game: untyped = office.world.game
  if not game.isLedByHuman(team): return
  let finances = game.findFinances(team, game.clubs[team].lastMonth.balance)
  office.display.tell(game.tellOpinion(team, finances, office.overflowsTrust))

method openCompetition(office: OwnFrontOffice; competition: CompetitionId) =
  office.doors.openCompetition(competition)

method openPlayerTables(office: OwnFrontOffice; competition: CompetitionId) =
  let world = office.world
  office.showPlayerTables(competition, proc (competition: CompetitionId): auto =
    for player in world.game.players.items.mitems: player.isMarked = false
    (seasons: world.readSeasons(competition), tooFew: world.countTooFew(competition)))

method addManager(office: OwnFrontOffice; game: Game; team: ClubId; manager: Manager) =
  let news = News()
  office.world.join(team, manager, news)
  news.show(office.display)

method releaseManager(office: OwnFrontOffice; team: ClubId) = office.world.resign(team)

method readBestManagers(office: OwnFrontOffice): seq[BestManager] = office.store.bestManagers

method storeRetirement(office: OwnFrontOffice; game: Game; free: HumanId) =
  office.world.game = game
  office.world.removePerson(free)

method storeHoliday(office: OwnFrontOffice; human: HumanId; isOnHoliday: bool) =
  office.world.game.humans[human].isOnHoliday = isOnHoliday

method save(office: OwnFrontOffice; isSilent: bool) =
  if not isSilent:
    let name = office.store.nameOf(office.store.slot.get)
    office.display.showBusy(tellSaving(name), noticeableTime)
  try: office.store.save(office.world)
  except SavedGameError as error:
    office.display.tell(Message(heading: gameName, title: "Save Game", text: error.msg))

method keepPreferences(office: OwnFrontOffice) =
  office.store.keepPreferences(office.display.preferences, office.display.matchSpeed)

method quit(office: OwnFrontOffice) = office.doors.leave()
