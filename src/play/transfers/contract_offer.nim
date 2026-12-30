## Let a manager offer a player a contract.

import std/options
import ../../sim/clubs/finances
import ../../sim/games
import ../../sim/transfers/contracts
import ../../ui/[contract, display, languages, names, page_parts]
import trade

type OfferKind* = enum
  ## What depends on it whether the player signs.
  stayingPlayer, boughtPlayer, exchangedPlayer

const
  bonusExplanations: array[Bonus, tuple[title, text: Text]] = [
    (english"Win Bonus",
     english"For every match won in which the player is involved, he receives a bonus."),
    (english"Goal Bonus", english"For every goal the player scores, he receives a bonus."),
    (english"Promotion Bonus",
     english"If the club gains promotion, the player receives a wage increase."),
    (english"Domestic Trophy Bonus",
     english"If the club wins a domestic trophy, the player receives a wage increase."),
    (english"European Trophy Bonus",
     english"If the club wins a European trophy, the player receives a wage increase.")]
  negotiatedAmount = english"The amount to be paid is negotiated by the board."
  clauseExplanations: array[bigClubRelease .. freeOnExpiry, tuple[title, text: Text]] = [
    (english"Big-Club Release Clause",
     english("If a club of significantly higher stature makes an approach for the player, he is " &
       "entitled to be released from his contract. This clause applies from the day when he " &
       "signs.")),
    (english"Relegation Release Clause",
     english"If the club is relegated, the player is released from his contract."),
    (english"Non-Promotion Release Clause",
     english"If the club fails to win promotion, the player is released from his contract."),
    (english"Free Transfer On Expiry",
     english"The player is entitled to a free transfer at the end of his contract.")]

  wrongClauseExplanation = english("If a club of significantly higher stature makes an approach " &
    "for the player, he is entitled to be released from his contract. This clause does not apply " &
    "during the first year of the contract.") ## The original says so, but there it always applies.

proc explain(display: Display; view: ContractView; number: int; kept: set[Bug]) =
  ## Say what a bonus or a clause means that was clicked.
  proc tell(title, text: string) = display.tell(Message(team: view.club, title: title, text: text))
  for bonus, (title, text) in bonusExplanations:
    if number == firstBonusTarget + ord(bonus): 
      tell(title.tr, text.tr & " " & negotiatedAmount.tr)
  for clause, (title, text) in clauseExplanations:
    if number == firstClauseTarget + ord(clause):
      let isWrong = clause == bigClubRelease and wrongClauseWarning in kept
      tell(title.tr, if isWrong: wrongClauseExplanation.tr else: text.tr)

func nextWage(wage: float; isMore: bool): float =
  ## The next one that is easy to name, up or down. A wage is rounded as if it were
  ## a thousand times as much.
  var exact = wage
  result = wage
  while result == wage:
    exact += (if isMore: 1.0 else: -1.0)
    result = roundDown(exact * 1000) * 0.001

func turnWage(view: ContractView; change: StepperChange): float =
  ## The wage after a click.
  let old = view.offered.wage
  let chosen = case change
    of less: nextWage(old, isMore = false)
    of more: nextWage(old, isMore = true)
    of startAgain: view.demanded.wage
  min(max(chosen, leastWage), view.mostWage)

func turnYear(view: ContractView; change: StepperChange; today: Date): int =
  ## The year in which the contract is to end, after a click.
  let old = view.offered.ends.get.year
  let chosen = case change
    of less: old - 1
    of more: old + 1
    of startAgain: view.demanded.ends.get.year
  clamp(chosen, today.year + 1, today.year + mostYears)

proc begin(trade: Trade; id: PlayerId; club: ClubId;
           isNewClub: bool): ContractView =
  ## What is on the page at first: all that the player wants, if the board allows that.
  let usual = roundDown(trade.limitWage(club, id))
  let demanded = trade.demandContract(id, club, isNewClub)
  let standing = trade.findStanding(club, withFunds = false)
  result = ContractView(player: id, club: club, isNewClub: isNewClub, demanded: demanded,
                        offered: demanded)
  result.mostWage = limitWage(usual, demanded.wage, trade.countFunds(club), standing)
  result.offered.wage = min(demanded.wage, result.mostWage)

proc change(display: Display; game: Game; view: var ContractView; number: int): bool =
  ## Follow a click on the buttons for the wage and the end. False if it was somewhere else.
  template showChange(stepper: Stepper; place, chosen: untyped) =
    let value = chosen
    if value != place:
      place = value
      display.change(newAmountPart(display.lettering, game, view, stepper))
  let wageChange = wageStepper.findChange(number)
  let endChange = endStepper.findChange(number)
  if wageChange.isSome:
    showChange(wageStepper, view.offered.wage, view.turnWage(wageChange.get))
  if endChange.isSome:
    showChange(endStepper, view.offered.ends.get.year,
               view.turnYear(endChange.get, game.today.get))
  wageChange.isSome or endChange.isSome

proc isSureToCancel(display: Display; game: Game; view: ContractView; kind: OfferKind): bool =
  ## Without a contract, nothing comes of a transfer.
  let name = game.players[view.player].fullName
  let consequence = case kind
    of stayingPlayer: return true
    of boughtPlayer:
      tr("If you cancel the offer of a contract, {player}'s transfer will not go ahead.",
         player = name)
    of exchangedPlayer:
      tr("If you cancel the offer of a contract, {player} will be removed from the part-exchange " &
         "deal.", player = name)
  display.confirm(Message(team: view.club, title: tr"Cancel Contract Offer",
                          text: consequence & " >" & tr"Cancel the contract offer ?"))

proc offerContract*(display: Display; trade: Trade; id: PlayerId; club: ClubId;
                    kind: OfferKind): Option[Contract] =
  ## What the manager of a club offers a player, or none.
  template game: untyped = trade.game
  trade.look
  var view = trade.begin(id, club, isNewClub = kind != stayingPlayer)
  while true:
    display.show(contractPage(display.lettering, game, view))
    var number = display.ask
    while display.change(game, view, number) or
        number == firstPartTarget + ord(view.part):
      number = display.ask
    if number == offerTarget: return some(view.offered)
    if number == doneTarget and display.isSureToCancel(game, view, kind): break
    for part in ContractPart:
      if number == firstPartTarget + ord(part): view.part = part
    display.explain(view, number, trade.kept)
  none(Contract)
