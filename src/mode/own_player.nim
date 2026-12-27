## Let a manager decide what becomes of one of their players.

import std/options
import ../sim/[contracts, games, own_players]
import ../ui/[bars, display, money, names, player_options]
import asking_price, contract_offer, transfer_office

const
  listedMorale = -5
  reservesMorale = -10

type Office = object
  ## The player and those around him, as they were before the last click.
  display: Display
  rules: TransferOffice
  game: Game
  id: PlayerId
  team: ClubId

template player(office: Office): untyped = office.game.players[office.id]

template club(office: Office): untyped = office.game.clubs[office.team]

func name(office: Office): string = office.player.fullName

func surname(office: Office): string = office.player.secondName

proc confirm(office: Office; title, question: string): bool =
  office.display.confirm(Message(team: office.team, title: title, text: question))

proc tell(office: Office; title, text: string) =
  office.display.tell(Message(team: office.team, title: title, text: text))

proc change(office: Office; status: TransferStatus) =
  ## Put the player on another list, or on none.
  var player = office.player
  player.transferStatus = status
  office.rules.storePlayer(office.id, player)

proc refuseToKeep(office: Office) =
  office.tell("Requested Move", office.name & " is currently on the transfer list at his own " &
              "request. He is out of contract, so you cannot prevent him leaving.")

proc listForTransfer(office: Office) =
  if not office.confirm("Transfer List", "Place " & office.name & " on the transfer list ?"):
    return
  office.tell(office.surname & " Transfer Listed",
              office.name & " has now been transfer listed.")
  office.change(forSale)
  if office.player.askingPrice == 0:
    var player = office.player
    player.transferStatus = forSale
    player.askingPrice = office.rules.estimateWorth(office.id)
    office.rules.storePlayer(office.id, player)
  if office.player.transferStatus notin {forSale, wantsToGo}:
    office.rules.changeMorale(office.id, listedMorale)

proc listForLoan(office: Office) =
  if office.player.hasWorkPermit and office.player.isLeavingAnyway: office.refuseToKeep
  elif not office.player.canListForLoan:
    office.tell("Board Veto", "The board have refused to sanction the listing of " & office.name &
                " for loan.")
  elif office.confirm("List For Loan", "Place " & office.name & " on the list for loan ?"):
    office.tell(office.surname & " Listed For Loan",
                office.name & " has now been listed for loan.")
    office.change(forLoan)

proc loseConfidence(office: Office; loss: int) =
  ## Let the board trust its manager less, also in what it remembers.
  var club = office.rules.readGame.clubs[office.team]
  club.changeConfidence(-loss)
  club.pastConfidence = (club.pastConfidence + club.confidence) div 2
  office.rules.storeClub(office.team, club)

proc confirmRelease(office: Office): bool =
  let question =
    if office.player.isContractOver: "Release " & office.name & " on a free transfer ?"
    else: office.name & " is still under contract. If you release him on a free transfer, you " &
          "will have to pay " &
          describeAmount(office.player.findCompensation(office.game.today.get)) &
          " compensation. >Release him on a free transfer ?"
  office.confirm("Free Transfer", question)

proc releaseForNothing(office: Office): bool =
  ## Returns whether the player is gone.
  if not office.confirmRelease: return false
  let worth = office.rules.estimateWorth(office.id)
  let decision = judgeFreeTransfer(office.player, worth,
                                   office.rules.findStanding(office.team, withFunds = true),
                                   office.rules.readGame.priceLevel)
  if decision.opinion == refused:
    office.tell(office.name & " in Free Transfer veto !", "The Board have refused to sanction " &
                "the release of " & office.name & " on a Free Transfer.")
  else:
    office.tell(office.surname & " Released On A Free",
                office.name & " has now been released on a free transfer.")
    office.rules.release(office.id)
  if decision.opinion == surprised:
    office.tell(office.name, "The Board are somewhat surprised at your decision to release " &
                office.name & " on a Free Transfer.")
  if decision.opinion != agreed: office.loseConfidence(decision.lostConfidence)
  decision.opinion != refused

proc setAskingPrice(office: Office) =
  let price = office.display.choosePrice(office.rules, office.id)
  if price.isNone: return
  let isAutomatic = price.get == 0
  var player = office.player
  player.isPriceFixed = player.isPriceFixed or not isAutomatic
  office.rules.storePlayer(office.id, player)
  let news =
    if isAutomatic: " will now change automatically according to his performance. It is " &
      "currently at " & describeAmount(office.rules.estimateWorth(office.id))
    else: " has now been set to " & describeAmount(price.get)
  office.tell(office.surname & " Asking Price", office.name & "'s asking price" & news & ".")
  player.askingPrice = price.get
  office.rules.storePlayer(office.id, player)

proc removeFromList(office: Office) =
  if office.player.isLeavingAnyway: office.refuseToKeep
  elif office.confirm("Remove From List", "Remove " & office.name & " from the transfer list ?"):
    office.tell(office.surname & " Removed From List",
                office.name & " has now been removed from the transfer list.")
    office.change(undecided)

proc makeAvailable(office: Office) =
  if office.confirm("Make Available", "Make " & office.name & " available for transfer ?"):
    office.tell(office.surname & " Made Available",
                office.name & " has now been made available for transfer.")
    office.change(undecided)

proc offerContract(office: Office) =
  let offer = office.display.offerContract(office.rules, office.id, office.team, stayingPlayer)
  if offer.isNone: return
  office.tell(office.surname & " Receives Offer",
              office.name & " has received your offer of a new contract.")
  var player = office.player
  player.offer = offer
  office.rules.storePlayer(office.id, player)

proc withdrawOffer(office: Office) =
  if office.confirm("Withdraw Contract Offer",
                    "Withdraw offer of a new contract for " & office.name & " ?"):
    office.tell(office.surname & " Contract Withdrawn",
                "The offer of a new contract has now been withdrawn from " & office.name & ".")
    var player = office.player
    player.offer = none(Contract)
    office.rules.storePlayer(office.id, player)

proc recallFromLoan(office: Office) =
  let host = office.game.clubs[office.player.loanClub.get].englishLongName
  if office.confirm("Recall From Loan", "Recall " & office.name & " from loan at " & host & " ?"):
    office.tell(office.surname & " Recalled", host & " have received your request, and " &
                office.name & " will return from loan tomorrow.")
    var player = office.player
    player.loanUse = recalled
    office.rules.storePlayer(office.id, player)

proc sendToReserves(office: Office): bool =
  ## Returns whether the player is gone.
  let team = office.club.englishLongName
  result = office.confirm("Demote To B Squad", "Demote " & office.name & " from the " & team &
                          " squad to the B team ?")
  if result:
    office.tell(office.surname & " Sent To B Team", office.name & " has been relegated from " &
                "the " & team & " squad to their B team.")
    office.rules.changeMorale(office.id, reservesMorale)
    office.rules.move(office.id, office.club.reserves.get)

proc carryOut(office: Office; option: OwnPlayerOption): bool =
  ## Do what was chosen. Returns whether the player has left the team.
  case option
  of listForTransfer: office.listForTransfer
  of listForLoan: office.listForLoan
  of freeTransfer: result = office.releaseForNothing
  of setAskingPrice: office.setAskingPrice
  of removeFromList: office.removeFromList
  of makeAvailable: office.makeAvailable
  of offerContract: office.offerContract
  of withdrawOffer: office.withdrawOffer
  of recallFromLoan: office.recallFromLoan
  of sendToReserves: result = office.sendToReserves

proc canSendToReserves(office: Office): bool =
  ## Has the club reserves, and is there room for him?
  office.club.reserves.isSome and
    office.rules.askBoards(office.id, office.club.reserves.get) == agreed

proc listOptions(office: Office): seq[OwnPlayerOption] =
  ## Nothing can be done while the team is in a match.
  if office.club.matchPhase == noMatch:
    result = office.game.listOwnOptions(office.id, office.canSendToReserves)

proc decideAboutPlayer*(display: Display; rules: TransferOffice; id: PlayerId) =
  ## Show what can be done about a player of a person's team until they leave it or he is gone.
  while true:
    let game = rules.readGame
    let office = Office(display: display, rules: rules, game: game, id: id,
                        team: game.players[id].club.get)
    let options = office.listOptions
    display.show(ownPlayerPage(display.lettering, game, id, options))
    let number = display.ask
    if number == doneTarget: return
    for option in options:
      if number == ord(option) and office.carryOut(option): return
