## The boards of clubs and the associations of countries, in the place of the original's: what they
## think of their managers, and how a manager comes and goes.

import std/[options, sets]
import original_saves/original_memory
import sim/[games, teams]
import sim/clubs/finances
import sim/managers/boards
import ui/[board_news, display]
import computer, live_game, live_jobs, live_tables, partial_game, processor, stand_ins

const
  tellOpinionAt* = 0x51E60'u32
  securityAt = 0x52A64'u32
  demandsAt = 0x52B54'u32
  engageAt* = 0x52CB8'u32
  dismissAt* = 0x52F30'u32

type Boards* = ref object
  computer*: Computer
  partial*: PartialGame

template game*(boards: Boards): untyped = boards.partial.game

template memory*(boards: Boards): untyped = boards.computer.memory

proc newBoards*(computer: Computer): Boards =
  Boards(computer: computer, partial: computer.memory.newPartialGame)

proc refreshTeam*(boards: Boards; team: ClubId) =
  ## A team with its manager and with where it is from.
  let partial = boards.partial
  partial.refreshLedClub(team)
  let nation = boards.game.clubs[team].nation
  if nation.isSome: partial.refresh(nation.get)

proc storeManager(boards: Boards; id: ManagerId) =
  boards.memory.writeManager(id, boards.game.managers[id])

proc dismiss*(boards: Boards; team: ClubId) =
  ## Take the job from the manager of a team, if it has one.
  boards.partial.refreshLedClub(team)
  let id = boards.game.clubs[team].manager
  boards.game.dismiss(team)
  boards.memory.writeClub(team, boards.game.clubs[team])
  if id.isSome: boards.storeManager(id.get)

proc listInvolved(club: Club): HashSet[PlayerId] =
  ## Whom the plans of a manager were about.
  result = initHashSet[PlayerId]()
  for i in 0 ..< club.squadSize:
    if club.squad[i].isSome: result.incl club.squad[i].get
  for place in club.shortlist:
    if place.player.isSome: result.incl place.player.get

proc expectPlace(boards: Boards; team: ClubId) =
  ## Let the board of a club say what place it expects of a new manager.
  let division = boards.game.clubs[team].division
  if division.isNone: return
  let table = boards.memory.readTableOf(division.get, team)
  if table.isNone: return
  let expected = boards.memory.readExpectedPlace(team, division.get)
  boards.memory.writeExpectedPlace(team, division.get, table.get.expectPlace(team, expected))

proc engage*(boards: Boards; team: ClubId; id: ManagerId) =
  ## Give a manager the job at a team that has none.
  let (memory, partial) = (boards.memory, boards.partial)
  partial.refreshFacts
  partial.refresh(team)
  partial.refresh(id)
  let players = boards.game.clubs[team].listInvolved
  for player in players: partial.refresh(player)
  boards.game.engage(team, id)
  memory.writeClub(team, boards.game.clubs[team])
  boards.storeManager(id)
  for player in players: memory.writePlayer(player, boards.game.players[player])
  if not boards.game.isNational(team): boards.expectPlace(team)
  memory.forgetAnswers(team)

proc tellOpinion*(boards: Boards; display: Display; team: ClubId) =
  ## Tell a person what the board thinks of them. It has nothing to say to the computer.
  let partial = boards.partial
  partial.refreshFacts
  boards.refreshTeam(team)
  if not boards.game.isLedByHuman(team): return
  partial.refreshWithNames(team)
  partial.refreshDivisions(team)
  let lastProfit = boards.game.clubs[team].lastMonth.balance
  display.tell(boards.game.tellOpinion(team, boards.game.findFinances(team, lastProfit),
                                        overflows = true))

proc judge(boards: Boards; team: ClubId): Job =
  boards.partial.refreshFacts
  boards.refreshTeam(team)
  boards.game.judge(team, overflows = true)

proc listenToBoards*(computer: Computer; display: Display; boards: Boards) =
  ## Take over all of this.
  template takeOver(listing: Address; team, work: untyped) =
    computer.standInFor(listing, proc (computer: Computer; registers {.inject.}: Registers) =
      let team = ClubId(registers.readShort(eax))
      work)
  computer.standInFor(securityAt, proc (computer: Computer; registers: Registers): int32 =
    int32(boards.judge(ClubId(registers.readShort(eax))).security))
  computer.standInFor(demandsAt, proc (computer: Computer; registers: Registers): int32 =
    int32(boards.judge(ClubId(registers.readShort(eax))).demands))
  takeOver(tellOpinionAt, team): boards.tellOpinion(display, team)
  takeOver(dismissAt, team): boards.dismiss(team)
  takeOver(engageAt, team): boards.engage(team, ManagerId(registers.readShort(edx)))
