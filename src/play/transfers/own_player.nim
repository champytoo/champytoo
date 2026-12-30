## Let a manager decide what becomes of one of their players, and at which price.

import std/options
import ../../sim/games
import ../../sim/clubs/finances
import ../../sim/transfers/[contracts, player_choices]
import ../../ui/[bids, display, languages, names, page_parts, player, wording]
import contract_offer, trade

# --- Asking price ---
# Let a manager choose the price of one of their players.

const priceStep = 1000.0 ## also the lowest price

func turn(view: AskingPriceView; change: StepperChange; worth: float): float =
  ## The price after a click.
  let chosen = case change
    of less: stepFrom(view.price, -priceStep)
    of more: stepFrom(view.price, priceStep)
    of startAgain: worth
  max(min(chosen, view.limit), priceStep)

proc choosePrice*(display: Display; trade: Trade; id: PlayerId): Option[float] =
  ## The new price, which is 0 if it is to follow what the player is worth, or none.
  template game: untyped = trade.game
  trade.look
  let worth = trade.estimateWorth(id)
  var view = AskingPriceView(player: id, estimate: roundDown(worth), price: roundDown(worth),
                             limit: game.players[id].limitPrice(worth))
  display.show(askingPricePage(display.lettering, game, view))
  while true:
    let number = display.ask
    let change = priceStepper.findChange(number)
    if change.isSome:
      let price = view.turn(change.get, worth)
      if price != view.price:
        view.price = price
        display.change(newPricePart(display.lettering, game, view))
    elif number == setPriceTarget: return some(view.price)
    elif number == automaticTarget: return some(0.0)
    elif number == doneTarget: break
  none(float)

# --- Own player ---
# Let a manager decide what becomes of one of their players.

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
  talk.tell(tr"Requested Move",
            tr("{player} is currently on the transfer list at his own request. He is out of " &
               "contract, so you cannot prevent him leaving.", player = talk.name))

proc listForTransfer(talk: Talk) =
  if not talk.confirm(tr"Transfer List",
                      tr("Place {player} on the transfer list ?", player = talk.name)): return
  talk.tell(tr("{player} Transfer Listed", player = talk.surname),
            tr("{player} has now been transfer listed.", player = talk.name))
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
    talk.tell(tr"Board Veto",
              tr("The board have refused to sanction the listing of {player} for loan.",
                 player = talk.name))
  elif talk.confirm(tr"List For Loan",
                    tr("Place {player} on the list for loan ?", player = talk.name)):
    talk.tell(tr("{player} Listed For Loan", player = talk.surname),
              tr("{player} has now been listed for loan.", player = talk.name))
    talk.player.transferStatus = forLoan

proc loseConfidence(talk: Talk; loss: int) =
  ## Let the board trust its manager less.
  talk.club.loseConfidence(loss)

proc confirmRelease(talk: Talk): bool =
  let question =
    if talk.player.isContractOver:
      tr("Release {player} on a free transfer ?", player = talk.name)
    else:
      let amount = describeAmount(talk.player.findCompensation(talk.game.today.get))
      tr("{player} is still under contract. If you release him on a free transfer, you will have " &
         "to pay {amount} compensation.", player = talk.name, amount = amount) & " >" &
        tr"Release him on a free transfer ?"
  talk.confirm(tr"Free Transfer", question)

proc releaseForNothing(talk: Talk): bool =
  ## Returns whether the player is gone.
  if not talk.confirmRelease: return false
  let worth = talk.trade.estimateWorth(talk.id)
  let decision = judgeFreeTransfer(talk.player, worth,
                                   talk.trade.findStanding(talk.team, withFunds = true),
                                   overflows = overflowingTrust in talk.trade.kept)
  if decision.opinion == refused:
    talk.tell(tr("{player} in Free Transfer veto !", player = talk.name),
              tr("The Board have refused to sanction the release of {player} on a Free Transfer.",
                 player = talk.name))
  else:
    talk.tell(tr("{player} Released On A Free", player = talk.surname),
              tr("{player} has now been released on a free transfer.", player = talk.name))
    talk.trade.release(talk.id)
  if decision.opinion == surprised:
    talk.tell(talk.name,
              tr("The Board are somewhat surprised at your decision to release {player} on a " &
                 "Free Transfer.", player = talk.name))
  if decision.opinion != agreed: talk.loseConfidence(decision.lostConfidence)
  decision.opinion != refused

proc setAskingPrice(talk: Talk) =
  let price = talk.display.choosePrice(talk.trade, talk.id)
  if price.isNone: return
  let isAutomatic = price.get == 0
  if not isAutomatic or stuckPrice notin talk.trade.kept:
    talk.player.isPriceFixed = not isAutomatic
  let news =
    if isAutomatic:
      tr("{player}'s asking price will now change automatically according to his performance. It " &
         "is currently at {price}.", player = talk.name,
         price = describeAmount(talk.trade.estimateWorth(talk.id)))
    else: tr("{player}'s asking price has now been set to {price}.", player = talk.name,
             price = describeAmount(price.get))
  talk.tell(tr("{player} Asking Price", player = talk.surname), news)
  talk.player.askingPrice = price.get

proc removeFromList(talk: Talk) =
  if talk.player.isLeavingAnyway: talk.refuseToKeep
  elif talk.confirm(tr"Remove From List",
                    tr("Remove {player} from the transfer list ?", player = talk.name)):
    talk.tell(tr("{player} Removed From List", player = talk.surname),
              tr("{player} has now been removed from the transfer list.", player = talk.name))
    talk.player.transferStatus = undecided

proc makeAvailable(talk: Talk) =
  if talk.confirm(tr"Make Available",
                  tr("Make {player} available for transfer ?", player = talk.name)):
    talk.tell(tr("{player} Made Available", player = talk.surname),
              tr("{player} has now been made available for transfer.", player = talk.name))
    talk.player.transferStatus = undecided

proc offerContract(talk: Talk) =
  let offer = talk.display.offerContract(talk.trade, talk.id, talk.team, stayingPlayer)
  if offer.isNone: return
  talk.tell(tr("{player} Receives Offer", player = talk.surname),
            tr("{player} has received your offer of a new contract.", player = talk.name))
  talk.player.offer = offer

proc withdrawOffer(talk: Talk) =
  if talk.confirm(tr"Withdraw Contract Offer",
                  tr("Withdraw offer of a new contract for {player} ?", player = talk.name)):
    talk.tell(tr("{player} Contract Withdrawn", player = talk.surname),
              tr("The offer of a new contract has now been withdrawn from {player}.",
                 player = talk.name))
    talk.player.offer = none(Contract)

proc recallFromLoan(talk: Talk) =
  let host = talk.game.clubs[talk.player.loanClub.get].englishLongName
  if talk.confirm(tr"Recall From Loan", tr("Recall {player} from loan at {club} ?",
                                           player = talk.name, club = host)):
    talk.tell(tr("{player} Recalled", player = talk.surname),
              tr("{club} have received your request, and {player} will return from loan tomorrow.",
                 club = host, player = talk.name))
    talk.player.loanUse = recalled

proc sendToReserves(talk: Talk): bool =
  ## Returns whether the player is gone.
  let team = talk.club.englishLongName
  result = talk.confirm(tr"Demote To B Squad",
                        tr("Demote {player} from the {club} squad to the B team ?",
                           player = talk.name, club = team))
  if result:
    talk.tell(tr("{player} Sent To B Team", player = talk.surname),
              tr("{player} has been relegated from the {club} squad to their B team.",
                 player = talk.name, club = team))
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
    talk.game.listOwnOptions(talk.id, talk.canSendToReserves, talk.trade.kept)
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
