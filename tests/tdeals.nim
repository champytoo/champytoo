## What people decide about players, on the port's pages and the original's.

import std/options
import host/[computer, deals_bridge, live_game, processor]
import original_saves/original_memory
import sim/[contracts, games, named_values, own_players]
import pairs, player, states, suites

const
  arsenal = ClubId(592)
  chelsea = ClubId(620)
  barcelona = ClubId(1843) ## which has reserves of its own
  poorTeams = [ClubId(607), ClubId(636)] ## Brentford and Doncaster
  yesControl = 1
  noControl = 0


proc open[T: State | string](snapshot: T; prepare: proc (memory: OriginalMemory) = nil): Pair =
  result = newPair(snapshot, prepare)
  result.ignoresAnswers = true

proc decide(pair: Pair; id: PlayerId; option: OwnPlayerOption; saysYes = true) =
  ## Choose something for a player if it is offered, answer the question and leave.
  let where = "player " & $id & ", " & $option
  pair.begin(decideAboutPlayerAt, {eax: int(id)}, where)
  if pair.original.has(ord(option)): pair.press(ord(option), where)
  var steps = 0
  while pair.original.answer[].isNone:
    let isAsked = not pair.original.has(doneControl)
    inc steps
    pair.press(if not isAsked: doneControl elif saysYes: yesControl else: noControl,
               where & ", step " & $steps)

proc choosePrice(pair: Pair; id: PlayerId) =
  ## Every button for the asking price.
  let where = "price of " & $id
  pair.begin(decideAboutPlayerAt, {eax: int(id)}, where)
  let endings = if pair.original.has(ord(setAskingPrice)): @[4, 5, doneControl] else: @[]
  for ending in endings:
    pair.press(ord(setAskingPrice), where)
    for button in [1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 3, 1]:
      pair.press(button, where & ", button " & $button)
    pair.press(ending, where & ", ending " & $ending)
    if ending != doneControl: pair.press(doneControl, where & ", told")
  require pair.press(doneControl, where & ", done").isSome

proc offerContract(pair: Pair; id: PlayerId) =
  ## Every button for a contract.
  let where = "contract of " & $id
  pair.begin(decideAboutPlayerAt, {eax: int(id)}, where)
  for ending in [50, doneControl]:
    pair.press(ord(offerContract), where)
    for button in [10, 10, 10, 11, 11, 12, 11, 13, 13, 13, 14, 14, 15, 14, 40, 0, doneControl]:
      pair.press(button, where & ", button " & $button)
    for (part, first) in [(41, 20), (42, 30)]:
      pair.press(part, where & ", part " & $part)
      for item in first .. first + 4:
        if pair.original.has(item):
          pair.press(item, where & ", item " & $item)
          if item != 34: pair.press(doneControl, where & ", item read")
    pair.press(40, where & ", back")
    pair.press(ending, where & ", ending " & $ending)
    if ending == 50: pair.press(doneControl, where & ", told")
  require pair.press(doneControl, where & ", done").isSome

proc varyPlayers(team: ClubId): proc (memory: OriginalMemory) =
  ## Give the players of a team every state that matters on these pages.
  result = proc (memory: OriginalMemory) =
    let club = memory.readClub(team)
    for i in 0 ..< club.squadSize:
      let id = club.squad[i].get
      var player = memory.readPlayer(id)
      player.transferStatus = [undecided, forSale, wantsToGo, forLoan, keptByClub][i mod 5]
      player.settled = 4 * i
      player.isContractOver = i mod 7 == 2
      player.hasWorkPermit = i mod 11 != 3
      if i mod 4 == 1: player.offer = some(player.contract)
      if i mod 6 in 4 .. 5:
        player.isOnLoan = true
        player.loanClub = some(chelsea)
        player.loanUse = unused.after(i mod 4)
      if i mod 3 == 1: player.askingPrice = 1_250_000
      memory.writePlayer(id, player)

proc checkDecisions(pair: Pair; team: ClubId; turn: int) =
  ## Something else for every player, and what follows from it.
  let club = pair.original.computer.memory.readClub(team)
  for i in 0 ..< club.squadSize:
    let options = listOwnOptions(pair.original.computer.memory.readGame, club.squad[i].get, true)
    pair.decide(club.squad[i].get, options[(i + turn) mod options.len], saysYes = i mod 9 != 8)
  pair.compareEverything

suite "deciding about a player of one's own":
  test "has the original's asking price":
    let pair = open(mainMenu)
    let club = pair.original.computer.memory.readClub(arsenal)
    for i in countup(0, club.squadSize - 1, 5): pair.choosePrice(club.squad[i].get)
    pair.compareEverything

  test "has the original's contract":
    let pair = open(mainMenu)
    let club = pair.original.computer.memory.readClub(arsenal)
    for i in countup(1, club.squadSize - 1, 5): pair.offerContract(club.squad[i].get)
    for team in poorTeams:
      pair.offerContract(pair.original.computer.memory.readClub(team).squad[0].get)
    pair.compareEverything

  for turn in 0 .. 5:
    test "has the original's consequences, " & $turn:
      let team = if turn mod 2 == 0: arsenal else: barcelona
      open(mainMenu, varyPlayers(team)).checkDecisions(team, turn)
