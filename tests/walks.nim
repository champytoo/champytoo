## Clicking through the pages for deals, on the port's pages and the original's.

import std/[options, sequtils]
import host/[guest_memory, layout, live_game, processor]
import sim/[fixtures, games]
import sim/market as trade
import pairs, player, states

const
  arsenal* = ClubId(592)
  chelsea* = ClubId(620)
  brentford* = ClubId(607)
  barcelona* = ClubId(1843)
  barcelonaReserves* = ClubId(1803)
  yesControl = 1
  noControl = 0
  factfile = 2
  refuseOffer = 5
  makeOffer = 6
  contractDetails = 40
  offerContract = 50
  mostSteps = 20 ## that a walk usually has

type Walk = object
  ## Clicks that are different each time, but the same for both.
  pair: Pair
  state: int
  isChoosing: bool ## a click on a player only takes him into the deal or out of it
  steps: int
  first: int ## what to click at the beginning, if it can be
  most: int ## steps, before the walk only goes back

func next(walk: var Walk; limit: int): int =
  walk.state = (walk.state * 1103 + 12345) mod 65521
  walk.state mod limit

func isOffer(numbers: seq[int]): bool = makeOffer in numbers
  ## Is it the page for making a bid?

func isDecision(numbers: seq[int]): bool =
  ## Is it the page for deciding about one?
  refuseOffer in numbers and doneControl notin numbers and not numbers.isOffer

func isContract(numbers: seq[int]): bool = offerContract in numbers and contractDetails in numbers
  ## Is it the page for offering a contract?

func isQuestion(numbers: seq[int]): bool =
  ## Is it one with `Yes` and `No`?
  yesControl in numbers and noControl in numbers and doneControl notin numbers and
    not numbers.isDecision and not numbers.isOffer

proc listChoices(walk: Walk): seq[int] =
  ## What can be clicked without going to the page of a player.
  result = walk.pair.original.controlNumbers
  if result.isContract:
    result.keepItIf(it != noControl)
    if walk.state mod 2 == 0: result = @[offerContract]
    return
  result.keepItIf(it < 10 or it == doneControl or walk.isChoosing)
  if result.isOffer: result.keepItIf(it != doneControl or walk.state mod 3 == 0)
  if result.isDecision or result.isQuestion or result.allIt(it in [factfile, doneControl]):
    result.keepItIf(it != factfile)
  if result.isQuestion: result.add yesControl

proc step(walk: var Walk; where: string) =
  ## One click. After many, only those that lead away.
  inc walk.steps
  let choices = walk.listChoices
  let choice = if walk.steps == 1 and walk.first in choices: walk.first
               elif walk.steps <= walk.most: choices[walk.next(choices.len)]
               elif choices.isDecision: refuseOffer
               elif doneControl in choices: doneControl
               elif walk.steps > 2 * walk.most: choices[walk.next(choices.len)] # out of a circle
               else: choices[^1]
  let isSwitch = choice == 1 and (choices.isOffer or choices.isDecision) or
    choice == 0 and choices.allIt(it == 0 or it >= 10)
  walk.isChoosing = isSwitch and not walk.isChoosing
  walk.pair.press(choice, where & ", step " & $walk.steps & " to " & $choice)

proc walk*(pair: Pair; listing: Address; registers: openArray[(Register, int)]; seed: int;
            first = -1; most = mostSteps) =
  ## Click through a page and all that it leads to.
  let where = "walk " & $seed
  var walk = Walk(pair: pair, state: seed + 77, first: first, most: most)
  pair.begin(listing, registers, where)
  while pair.original.answer[].isNone: walk.step(where)

proc appoint*(memory: GuestMemory; team: ClubId; human: int) =
  ## Let one more person lead a team.
  const
    humansAt = 0x18BBC8'u32.listed
    humanSize = 0x11FB
    holidayAt = 0x11FA
    humanCount = 0xA4495A'u32.listed
    managersAt = 0x1EFDB0'u32.listed
    managerSize = 0x27
    humanAt = 0x17
  let manager = memory.readClub(team).manager.get
  let record = humansAt + uint32(human * humanSize)
  memory.write(record, int16(manager))
  memory.write(record + holidayAt, 0'u8)
  memory.write(managersAt + uint32(int(manager) * managerSize + humanAt), uint8(human))
  memory.write(humanCount, uint8(human + 1))

proc shrink*(memory: GuestMemory; team: ClubId; count: int) =
  ## Let a team have fewer players, without a thought for those who go.
  var club = memory.readClub(team)
  club.squadSize = count
  memory.writeClub(team, club)

const shownLast* = @[(videoWindow.toListed, 0x10000), (0xADFE58'u32, 0x120)]
  ## The screen, and what is known of the pointer there. The original looks at the mouse each time
  ## that it works out how good a club is. All pages are compared when they are shown.

proc openTrade*(memory: GuestMemory): trade.Market =
  ## The market of today, for a test that needs to know what somebody is worth.
  trade.openMarket(memory.readGame, proc (date: Date; club: Option[ClubId]): seq[Fixture] = discard)

proc fillReserves*(memory: GuestMemory; count: int) =
  ## Let so many of Barcelona's players be in its second team.
  var (first, second) = (memory.readClub(barcelona), memory.readClub(barcelonaReserves))
  for i in 0 ..< count:
    dec first.squadSize
    let id = first.squad[first.squadSize].get
    var player = memory.readPlayer(id)
    player.club = some(barcelonaReserves)
    memory.writePlayer(id, player)
    second.squad[i] = some(id)
  second.squadSize = count
  memory.writeClub(barcelona, first)
  memory.writeClub(barcelonaReserves, second)

proc varyPlayers*(team: ClubId; turn: int): proc (memory: GuestMemory) =
  ## Give the players of a team every state that matters to those who want them.
  result = proc (memory: GuestMemory) =
    let club = memory.readClub(team)
    for i in 0 ..< club.squadSize:
      let id = club.squad[i].get
      var player = memory.readPlayer(id)
      let kind = i + turn
      player.transferStatus = [undecided, forSale, wantsToGo, forLoan, keptByClub, forSale,
                               released][kind mod 7]
      player.isContractOver = kind mod 5 == 2
      player.hasWorkPermit = kind mod 11 != 3
      if kind mod 4 == 1: player.clauses.incl bigClubRelease
      if kind mod 6 == 5:
        player.isOnLoan = true
        player.loanClub = some(if kind mod 12 == 5: arsenal else: brentford)
      if kind mod 3 == 1: player.askingPrice = 250_000
      memory.writePlayer(id, player)

proc openMenu*(prepare: proc (memory: GuestMemory) = nil): Pair =
  result = newPair(mainMenu, prepare)
  result.ignoresAnswers = true
