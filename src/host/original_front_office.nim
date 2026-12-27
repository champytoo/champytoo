## Do behind the port's menus what only the original can do so far.

import std/options
import ../mode/front_office
import ../sim/[games, manager_tables, team_kinds]
import ../ui/display
import best_managers, computer, guest_memory, joining, layout, live_desk, live_game, processor,
    team_requests

type OriginalFrontOffice = ref object of FrontOffice
  computer: Computer

const
  forgetMadeUp = 0x669CC'u32
  squadPage = 0x76154'u32
  boardPage = 0x51E60'u32
  competitionPage = 0x2FC94'u32
  playerTablesPage = 0x5E120'u32
  securityOf = 0x52A64'u32
  demandsOf = 0x52B54'u32
  saving = 0x45B48'u32
  farewell = 0x13238'u32 ## ends the program
  transferMenu = 0x12194'u32
  monthlyAwards = 0x291BC'u32
  annualAwards = 0x26558'u32

proc newFrontOffice*(computer: Computer; display: Display): FrontOffice =
  OriginalFrontOffice(computer: computer, display: display)

method readGame(office: OriginalFrontOffice): Game = office.computer.memory.readGame

method untilRecalled(office: OriginalFrontOffice; action: proc () {.gcsafe.}) =
  office.computer.untilRecalled(action)

method clearDesk(office: OriginalFrontOffice) =
  let computer = office.computer
  for club in computer.memory.listClubsWithMadeUp: computer.call(forgetMadeUp, {eax: int(club)})
  computer.memory.clearDesk

method noteTurn(office: OriginalFrontOffice) = office.computer.memory.noteTurn

method chooseTeam(office: OriginalFrontOffice; kind: var TeamKind): Option[ClubId] =
  office.computer.askForTeam(kind)

method open(office: OriginalFrontOffice; page: OfficePage) =
  let computer = office.computer
  case page
  of monthlyAwardsPage: computer.call(monthlyAwards, noRegisters)
  of annualAwardsPage: computer.call(annualAwards, noRegisters)
  of transfersPage: computer.call(transferMenu, noRegisters)

method openSquad(office: OriginalFrontOffice; team: ClubId) =
  office.computer.call(squadPage, {eax: int(team), edx: 0, ebx: 0})

method openBoard(office: OriginalFrontOffice; team: ClubId) =
  office.computer.call(boardPage, {eax: int(team)})

method openCompetition(office: OriginalFrontOffice; competition: CompetitionId) =
  office.computer.call(competitionPage, {eax: int(competition)})

method openPlayerTables(office: OriginalFrontOffice; competition: CompetitionId) =
  office.computer.call(playerTablesPage, {eax: int(competition)})

method chooseVacantTeam(office: OriginalFrontOffice; number: int): Option[ClubId] =
  office.computer.askForVacantTeam(number)

method addManager(office: OriginalFrontOffice; game: Game; team: ClubId; manager: Manager) =
  office.computer.join(game, team, manager)

method releaseManager(office: OriginalFrontOffice; team: ClubId) =
  office.computer.leave(team)

method readJob(office: OriginalFrontOffice; team: ClubId): Job =
  ## Both numbers have 16 bits.
  func toNumber(answer: int32): int = int(cast[int16](answer and 0xFFFF))
  Job(security: office.computer.call(securityOf, {eax: int(team)}).toNumber,
      demands: office.computer.call(demandsOf, {eax: int(team)}).toNumber)

method readBestManagers(office: OriginalFrontOffice): seq[BestManager] =
  office.computer.memory.readBestManagers

method storeRetirement(office: OriginalFrontOffice; game: Game; free: HumanId) =
  office.computer.memory.storeRetirement(game, free)

method storeHoliday(office: OriginalFrontOffice; human: HumanId; isOnHoliday: bool) =
  let memory = office.computer.memory
  var state: Human
  memory.refresh(human, state)
  state.isOnHoliday = isOnHoliday
  memory.writeHuman(human, state)

method save(office: OriginalFrontOffice; isSilent: bool) =
  office.computer.call(saving, {eax: ord(not isSilent)})

method quit(office: OriginalFrontOffice) =
  office.computer.memory.writeBytes(textPlace, "Ok\0")
  office.computer.call(farewell, {eax: int(textPlace)})
