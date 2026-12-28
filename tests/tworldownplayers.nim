## What people decide about their own players in a world and in the original.

import std/options
import dealings, known_runs, pairs, suites
import host/live_game
import original_saves/original_memory
import sim/[games, named_values]
import sim/transfers/[contracts, own_players]
from player import doneControl, has
from walks import arsenal, barcelona, chelsea

const
  poorTeams = [ClubId(607), ClubId(636)] ## Brentford and Doncaster
  (noControl, yesControl) = (0, 1)

proc decide(dealing: Dealing; id: PlayerId; option: OwnPlayerOption; saysYes: bool) =
  ## Choose something for a player if it is offered, answer the question and leave.
  let where = "player " & $id & ", " & $option
  dealing.decideAboutOwn(id, where, proc (pages: Pair) =
    if pages.port.has(ord(option)): pages.press(ord(option), where)
    while pages.port.answer[].isNone:
      let isAsked = not pages.port.has(doneControl)
      pages.press((if not isAsked: doneControl elif saysYes: yesControl else: noControl), where))

proc choosePrice(dealing: Dealing; id: PlayerId) =
  ## Every button for the asking price.
  let where = "price of " & $id
  dealing.decideAboutOwn(id, where, proc (pages: Pair) =
    let endings = if pages.port.has(ord(setAskingPrice)): @[4, 5, doneControl] else: @[]
    for ending in endings:
      pages.press(ord(setAskingPrice), where)
      for button in [1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 3, 1]:
        pages.press(button, where & ", button " & $button)
      pages.press(ending, where & ", ending " & $ending)
      if ending != doneControl: pages.press(doneControl, where & ", told")
    require pages.press(doneControl, where & ", done").isSome)

proc offerContract(dealing: Dealing; id: PlayerId) =
  ## Every button for a contract.
  let where = "contract of " & $id
  dealing.decideAboutOwn(id, where, proc (pages: Pair) =
    for ending in [50, doneControl]:
      pages.press(ord(offerContract), where)
      for button in [10, 10, 10, 11, 11, 12, 11, 13, 13, 13, 14, 14, 15, 14, 40, 0, doneControl]:
        pages.press(button, where & ", button " & $button)
      for (part, first) in [(41, 20), (42, 30)]:
        pages.press(part, where & ", part " & $part)
        for item in first .. first + 4:
          if pages.port.has(item):
            pages.press(item, where & ", item " & $item)
            if item != 34: pages.press(doneControl, where & ", item read")
      pages.press(40, where & ", back")
      pages.press(ending, where & ", ending " & $ending)
      if ending == 50: pages.press(doneControl, where & ", told")
    require pages.press(doneControl, where & ", done").isSome)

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

proc compareDecisions(team: ClubId; turn: int) =
  ## Something else for every player, and what follows from it.
  let dealing = newDealing(varyPlayers(team))
  for i, id in dealing.listSquad(team):
    let options = listOwnOptions(dealing.game, id, true)
    dealing.decide(id, options[(i + turn) mod options.len], saysYes = i mod 9 != 8)
  dealing.finish("turn " & $turn)

suite "a player of one's own in a world":
  comparedTest "has the original's asking price and contract":
    let dealing = newDealing()
    for i, id in dealing.listSquad(arsenal):
      if i mod 5 == 0: dealing.choosePrice(id)
      if i mod 5 == 1: dealing.offerContract(id)
    for team in poorTeams: dealing.offerContract(dealing.listSquad(team)[0])
    dealing.finish("prices and contracts")

  for turn in 0 .. 5:
    comparedTest "goes where the original lets him go, " & $turn:
      compareDecisions(if turn mod 2 == 0: arsenal else: barcelona, turn)
