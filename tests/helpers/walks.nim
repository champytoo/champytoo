## Clicking through the pages for deals, on ChampyToo's pages and the original's.

import std/[options, sequtils]
import pairs, player
import ../host/[addresses, live_game, processor]
import original_saves/original_memory
import sim/games
import sim/competitions/fixtures
import sim/transfers/market as trade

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

proc walkOn*(pair: Pair; seed: int; where: string; first = -1; most = mostSteps) =
  ## Click through whatever is open, and all that it leads to.
  var walk = Walk(pair: pair, state: seed + 77, first: first, most: most)
  while pair.original.answer[].isNone: walk.step(where)

proc walkAndLeave*(pair: Pair; first, seed: int; where: string) =
  ## Click on a control and through all that it leads to, until the same page is back. Then leave
  ## it.
  let controls = pair.original.controlNumbers
  var walk = Walk(pair: pair, state: seed + 77, first: -1, most: mostSteps)
  pair.press(first, where)
  while pair.original.answer[].isNone and pair.original.controlNumbers != controls:
    walk.step(where)
  if pair.original.answer[].isNone: pair.press(doneControl, where & ", done")

proc walk*(pair: Pair; listing: Address; registers: openArray[(Register, int)]; seed: int;
            first = -1; most = mostSteps) =
  ## Click through a page and all that it leads to.
  let where = "walk " & $seed
  pair.begin(listing, registers, where)
  pair.walkOn(seed, where, first, most)

proc appoint*(memory: OriginalMemory; team: ClubId; human: int) =
  ## Let one more person lead a team.
  const
    humansAt = 0x18BBC8'u32.listed
    humanSize = 0x11FB
    holidayAt = 0x11FA
    managersAt = 0x1EFDB0'u32.listed
    managerSize = 0x27
    humanAt = 0x17
  let manager = memory.readClub(team).manager.get
  let record = humansAt + uint32(human * humanSize)
  memory.write(record, int16(manager))
  memory.write(record + holidayAt, 0'u8)
  memory.write(managersAt + uint32(int(manager) * managerSize + humanAt), uint8(human))
  memory.write(humanCountAt, uint8(human + 1))

proc shrink*(memory: OriginalMemory; team: ClubId; count: int) =
  ## Let a team have fewer players, without a thought for those who go.
  var club = memory.readClub(team)
  club.squadSize = count
  memory.writeClub(team, club)

proc openTrade*(memory: OriginalMemory): trade.Market =
  ## The market of today, for a test that needs to know what somebody is worth.
  trade.openMarket(memory.readGame, proc (date: Date; club: Option[ClubId]): seq[Fixture] = @[],
                   kept = allBugs)

proc fillReserves*(memory: OriginalMemory; count: int) =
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

proc varyPlayers*(team: ClubId; turn: int): proc (memory: OriginalMemory) =
  ## Give the players of a team every state that matters to those who want them.
  result = proc (memory: OriginalMemory) =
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
