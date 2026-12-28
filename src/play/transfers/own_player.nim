## Let a manager decide what becomes of one of their players.

import std/options
import ../../sim/games
import ../../sim/transfers/[contracts, own_players]
import ../../ui/[bars, display, money, names, player_options]
import asking_price, contract_offer, trade

const
  listedMorale = -5
  reservesMorale = -10

type Talk = object
  ## What a manager is asked and told about one of their players.
  display: Display
  trade: Trade
  id: PlayerId
  team: ClubId

template game(talk: Talk): untyped = talk.trade.game

template player(talk: Talk): untyped = talk.game.players[talk.id]

template club(talk: Talk): untyped = talk.game.clubs[talk.team]

func name(talk: Talk): string = talk.player.fullName

func surname(talk: Talk): string = talk.player.secondName

proc confirm(talk: Talk; title, question: string): bool =
  talk.display.confirm(Message(team: talk.team, title: title, text: question))

proc tell(talk: Talk; title, text: string) =
  talk.display.tell(Message(team: talk.team, title: title, text: text))

proc refuseToKeep(talk: Talk) =
  talk.tell("Requested Move", talk.name & " is currently on the transfer list at his own " &
            "request. He is out of contract, so you cannot prevent him leaving.")

proc listForTransfer(talk: Talk) =
  if not talk.confirm("Transfer List", "Place " & talk.name & " on the transfer list ?"):
    return
  talk.tell(talk.surname & " Transfer Listed",
            talk.name & " has now been transfer listed.")
  let before = talk.player.transferStatus
  talk.player.transferStatus = forSale
  if talk.player.askingPrice == 0:
    let worth = talk.trade.estimateWorth(talk.id)
    talk.player.askingPrice = worth
  if before notin {forSale, wantsToGo}:
    talk.trade.changeMorale(talk.id, listedMorale)

proc listForLoan(talk: Talk) =
  if talk.player.hasWorkPermit and talk.player.isLeavingAnyway: talk.refuseToKeep
  elif not talk.player.canListForLoan:
    talk.tell("Board Veto", "The board have refused to sanction the listing of " & talk.name &
              " for loan.")
  elif talk.confirm("List For Loan", "Place " & talk.name & " on the list for loan ?"):
    talk.tell(talk.surname & " Listed For Loan",
              talk.name & " has now been listed for loan.")
    talk.player.transferStatus = forLoan

proc loseConfidence(talk: Talk; loss: int) =
  ## Let the board trust its manager less.
  talk.club.loseConfidence(loss)

proc confirmRelease(talk: Talk): bool =
  let question =
    if talk.player.isContractOver: "Release " & talk.name & " on a free transfer ?"
    else: talk.name & " is still under contract. If you release him on a free transfer, you " &
          "will have to pay " &
          describeAmount(talk.player.findCompensation(talk.game.today.get)) &
          " compensation. >Release him on a free transfer ?"
  talk.confirm("Free Transfer", question)

proc releaseForNothing(talk: Talk): bool =
  ## Returns whether the player is gone.
  if not talk.confirmRelease: return false
  let worth = talk.trade.estimateWorth(talk.id)
  let decision = judgeFreeTransfer(talk.player, worth,
                                   talk.trade.findStanding(talk.team, withFunds = true),
                                   overflows = overflowingTrust in talk.trade.kept)
  if decision.opinion == refused:
    talk.tell(talk.name & " in Free Transfer veto !", "The Board have refused to sanction " &
              "the release of " & talk.name & " on a Free Transfer.")
  else:
    talk.tell(talk.surname & " Released On A Free",
              talk.name & " has now been released on a free transfer.")
    talk.trade.release(talk.id)
  if decision.opinion == surprised:
    talk.tell(talk.name, "The Board are somewhat surprised at your decision to release " &
              talk.name & " on a Free Transfer.")
  if decision.opinion != agreed: talk.loseConfidence(decision.lostConfidence)
  decision.opinion != refused

proc setAskingPrice(talk: Talk) =
  let price = talk.display.choosePrice(talk.trade, talk.id)
  if price.isNone: return
  let isAutomatic = price.get == 0
  if not isAutomatic or stuckPrice notin talk.trade.kept:
    talk.player.isPriceFixed = not isAutomatic
  let news =
    if isAutomatic: " will now change automatically according to his performance. It is " &
      "currently at " & describeAmount(talk.trade.estimateWorth(talk.id))
    else: " has now been set to " & describeAmount(price.get)
  talk.tell(talk.surname & " Asking Price", talk.name & "'s asking price" & news & ".")
  talk.player.askingPrice = price.get

proc removeFromList(talk: Talk) =
  if talk.player.isLeavingAnyway: talk.refuseToKeep
  elif talk.confirm("Remove From List", "Remove " & talk.name & " from the transfer list ?"):
    talk.tell(talk.surname & " Removed From List",
              talk.name & " has now been removed from the transfer list.")
    talk.player.transferStatus = undecided

proc makeAvailable(talk: Talk) =
  if talk.confirm("Make Available", "Make " & talk.name & " available for transfer ?"):
    talk.tell(talk.surname & " Made Available",
              talk.name & " has now been made available for transfer.")
    talk.player.transferStatus = undecided

proc offerContract(talk: Talk) =
  let offer = talk.display.offerContract(talk.trade, talk.id, talk.team, stayingPlayer)
  if offer.isNone: return
  talk.tell(talk.surname & " Receives Offer",
            talk.name & " has received your offer of a new contract.")
  talk.player.offer = offer

proc withdrawOffer(talk: Talk) =
  if talk.confirm("Withdraw Contract Offer",
                  "Withdraw offer of a new contract for " & talk.name & " ?"):
    talk.tell(talk.surname & " Contract Withdrawn",
              "The offer of a new contract has now been withdrawn from " & talk.name & ".")
    talk.player.offer = none(Contract)

proc recallFromLoan(talk: Talk) =
  let host = talk.game.clubs[talk.player.loanClub.get].englishLongName
  if talk.confirm("Recall From Loan", "Recall " & talk.name & " from loan at " & host & " ?"):
    talk.tell(talk.surname & " Recalled", host & " have received your request, and " &
              talk.name & " will return from loan tomorrow.")
    talk.player.loanUse = recalled

proc sendToReserves(talk: Talk): bool =
  ## Returns whether the player is gone.
  let team = talk.club.englishLongName
  result = talk.confirm("Demote To B Squad", "Demote " & talk.name & " from the " & team &
                        " squad to the B team ?")
  if result:
    talk.tell(talk.surname & " Sent To B Team", talk.name & " has been relegated from " &
              "the " & team & " squad to their B team.")
    talk.trade.changeMorale(talk.id, reservesMorale)
    talk.trade.move(talk.id, talk.club.reserves.get)

proc carryOut(talk: Talk; option: OwnPlayerOption): bool =
  ## Do what was chosen. Returns whether the player has left the team.
  result = false
  case option
  of listForTransfer: talk.listForTransfer
  of listForLoan: talk.listForLoan
  of freeTransfer: result = talk.releaseForNothing
  of setAskingPrice: talk.setAskingPrice
  of removeFromList: talk.removeFromList
  of makeAvailable: talk.makeAvailable
  of offerContract: talk.offerContract
  of withdrawOffer: talk.withdrawOffer
  of recallFromLoan: talk.recallFromLoan
  of sendToReserves: result = talk.sendToReserves

proc canSendToReserves(talk: Talk): bool =
  ## Has the club reserves, and is there room for him?
  talk.club.reserves.isSome and
    talk.trade.askBoards(talk.id, talk.club.reserves.get) == agreed

proc listOptions(talk: Talk): seq[OwnPlayerOption] =
  ## Nothing can be done while the team is in a match.
  if talk.club.matchPhase == noMatch:
    talk.game.listOwnOptions(talk.id, talk.canSendToReserves)
  else: @[]

proc decideAboutPlayer*(display: Display; trade: Trade; id: PlayerId) =
  ## Show what can be done about a player of a person's team until they leave it or he is gone.
  while true:
    trade.look
    let talk = Talk(display: display, trade: trade, id: id,
                    team: trade.game.players[id].club.get)
    let options = talk.listOptions
    display.show(ownPlayerPage(display.lettering, trade.game, id, options))
    let number = display.ask
    if number == doneTarget: return
    for option in options:
      if number == ord(option) and talk.carryOut(option): return
