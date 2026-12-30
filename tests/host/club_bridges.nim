## Rules for clubs in the place of the original's: boards, small questions, and the choice of a
## team.

import std/[options, sets]
import addresses, computer, live_competitions, live_game, partial_game, processor
import io/[records, texts]
import original_saves/[fixture_reader, game_reader, original_memory]
import play/teams/team_pages
import sim/[bugs, games, teams]
import sim/clubs/[club_years, finances]
import sim/managers/[boards, manager_years]
import sim/matches/[match_verdicts, matches]
import sim/teams/[selection, team_kinds]
import ui/[board_news, competition_news, display]

# --- Boards bridge ---
# The boards of clubs and the associations of countries, in the place of the original's: what they
# think of their managers, and how a manager comes and goes.

const
  tellOpinionAt* = 0x51E60'u32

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
  boards.game.engage(team, id, allBugs)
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

# --- Board comments bridge ---
# What boards tell the people who play, for the parts of the original that know when.

const
  resultAt* = 0x528D8'u32
  eventAt* = 0x52810'u32
  positionAt* = 0x5271C'u32
  giftAt* = 0x525E0'u32
  newSeatsAt* = 0x526A8'u32
  retirementAt* = 0x529A0'u32

proc comment(boards: Boards; display: Display; message: Option[Message]) =
  ## Only people read what a board says.
  if message.isNone or not boards.game.isLedByHuman(message.get.team): return
  boards.partial.refreshWithNames(message.get.team)
  display.tell(message.get)

func readStack[T](computer: Computer; registers: Registers; number: int; kind: typedesc[T]): T =
  ## An argument, by the number of its first four bytes.
  computer.memory.read(registers[esp] + 4 * uint32(number + 1), T)

proc commentForBoards*(computer: Computer; display: Display; boards: Boards) =
  ## Take over all of these.
  proc takeOver(listing: Address; describe: proc (team: ClubId;
                  registers: Registers): Option[Message] {.gcsafe.}; stackArguments = 0) =
    computer.standInFor(listing, stackArguments = stackArguments,
                        standIn = proc (computer: Computer; registers: Registers) =
      let team = ClubId(registers.readShort(eax))
      boards.partial.refreshFacts
      boards.refreshTeam(team)
      boards.comment(display, describe(team, registers)))
  proc readWords(registers: Registers): string = computer.memory.readText(registers[ebx]).decode
  takeOver(resultAt, proc (team: ClubId; registers: Registers): Option[Message] =
    boards.game.commentOnResult(team, registers.readShort(edx), registers.readWords))
  takeOver(eventAt, proc (team: ClubId; registers: Registers): Option[Message] =
    boards.game.commentOnEvent(team, registers.readShort(edx), registers.readWords))
  takeOver(positionAt, proc (team: ClubId; registers: Registers): Option[Message] =
    let words = registers.readShort(edx).describePosition
    if words.isSome: some(Message(team: team, title: boards.game.titleOfVerdict(team),
        text: words.get))
    else: none(Message))
  takeOver(giftAt, stackArguments = 2, describe = proc (team: ClubId;
      registers: Registers): Option[Message] =
    some(boards.game.clubs[team].describeGift(team, computer.readStack(registers, 0, float64))))
  takeOver(newSeatsAt, stackArguments = 4, describe = proc (team: ClubId;
      registers: Registers): Option[Message] =
    var club = boards.game.clubs[team]
    club.capacity = computer.readStack(registers, 3, int32)
    some(club.describeGrowth(team, Growth(cost: computer.readStack(registers, 0, float64),
                                          seats: computer.readStack(registers, 2, int32)))))
  computer.standInFor(retirementAt, proc (computer: Computer; registers: Registers) =
    let team = ClubId(registers.readShort(eax))
    boards.partial.refreshFacts
    boards.refreshTeam(team)
    boards.partial.refreshWithNames(team)
    boards.partial.refreshWithNames(boards.game.clubs[team].manager.get)
    display.tell(boards.game.tellRetirement(team)))

# --- Club questions bridge ---
# Small things about clubs that routines of the original still ask for, or have noted.

const
  anything = -1

func readByte(registers: Registers; register: Register): int =
  int(cast[int8](registers[register] and 0xFF))

proc noteForm(computer: Computer; registers: Registers) =
  ## `eax` is the club, `edx` is 0 for a match at home, and `ebx` has what it was worth.
  let (memory, id) = (computer.memory, ClubId(registers.readShort(eax)))
  var club: Club
  memory.refresh(id, club)
  club.noteForm(isAtHome = registers.readByte(edx) == 0, registers.readByte(ebx))
  memory.writeClub(id, club)

proc countLedTeams(computer: Computer; registers: Registers): int32 =
  ## `eax` tells whether to count national teams or clubs, or both. The one in `edx` does not count,
  ## and those of people on holiday only if `ebx` says so.
  let (wanted, exception) = (registers.readByte(eax), ClubId(registers.readShort(edx)))
  var club: Club
  result = 0
  for team in computer.memory.listLedTeams(orOnHoliday = registers.readByte(ebx) != 0):
    computer.memory.refresh(team, club)
    if team != exception and wanted in [anything, ord(club.isNational)]: inc result

proc answerAboutClubs*(computer: Computer) =
  ## Take over from now on.
  computer.standInFor(noteFormAt, noteForm)
  computer.standInFor(countLedTeamsAt, countLedTeams)

# --- Selection bridge ---
# The players that the computer picks for a match, in the place of the original's choice.

const pickTeamAt* = 0x704A0'u32

func readOrder(registers: Registers): Order =
  ## What the original asks for: `eax` is the club, which is at home if `edx` is 0; `ebx` says
  ## whether the match is on, and `ecx` what the team wants.
  func low(register: Register): uint8 = uint8(registers[register] and 0xFF)
  Order(club: ClubId(registers[eax] and 0xFFFF), side: (if low(edx) == 0: homeSide else: awaySide),
        isDuringMatch: low(ebx) != 0, wish: low(ecx).meaning(Wish))

proc chooseTeams*(computer: Computer) =
  ## Take over the choice of teams from now on.
  let partial = computer.memory.newPartialGame
  computer.standInFor(pickTeamAt, proc (computer: Computer; registers: Registers) =
    let order = registers.readOrder
    let match = computer.memory.readMatch
    partial.refreshFacts
    partial.refreshTeam(order.club)
    if match.competition.isSome: partial.refresh(match.competition.get)
    var random = computer.memory.readRandom
    computer.memory.writeClub(order.club, partial.game.chooseTeam(match, order, random,
                                                               strangersAtHome = true))
    computer.memory.writeRandom(random))

# --- Team choice bridge ---
# The question which team somebody means, in the place of the original's.

const
  wastedRange = 5
  clubsNumber = 0'u8
  nationalNumber = 1'u8
  noTeam = 0xFFFF'u32

func readRequest(memory: OriginalMemory; registers: Registers; game: Game): TeamRequest =
  ## What the original asks for: `eax` is the address of the kind; `edx` which teams only; and `ebx`
  ## a team to leave out, or for a new manager his number.
  let number = registers[ebx] and 0xFFFF
  result.kind = memory.read(registers[eax], uint8).meaning(TeamKind)
  result.limit = case uint8(registers[edx] and 0xFF)
    of clubsNumber: onlyClubs
    of nationalNumber: onlyNational
    else: anyTeam
  if result.kind == vacantTeams: result = game.requestVacantTeam(int(number))
  elif number != noTeam: result.excluded = some(ClubId(number))

proc showTeamChoice*(computer: Computer; display: Display) =
  ## Take over the choice of a team.
  computer.standInFor(chooseTeamAt, proc (computer: Computer; registers: Registers): int32 =
    computer.call(drawNumberAt, {eax: wastedRange}) # or everything random would change after it
    let game = computer.memory.readGame
    let choice = display.chooseTeam(game, computer.memory.readRequest(registers, game))
    computer.memory.write(registers[eax], uint8(ord(choice.kind)))
    if choice.team.isSome: int32(choice.team.get) else: -1)
