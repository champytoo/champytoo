## Let a manager offer a player a contract.

import std/options
import ../sim/[amounts, contracts, games]
import ../ui/[bars, contract, display, names, stepper]
import transfer_office

type OfferKind* = enum
  ## What depends on it whether the player signs.
  stayingPlayer, boughtPlayer, exchangedPlayer

const
  leastWage = 100.0 ## before prices went up

  bonusExplanations: array[Bonus, tuple[title, text: string]] = [
    ("Win Bonus", "For every match won in which the player is involved, he receives a bonus."),
    ("Goal Bonus", "For every goal the player scores, he receives a bonus."),
    ("Promotion Bonus", "If the club gains promotion, the player receives a wage increase."),
    ("Domestic Trophy Bonus",
     "If the club wins a domestic trophy, the player receives a wage increase."),
    ("European Trophy Bonus",
     "If the club wins a European trophy, the player receives a wage increase.")]
  negotiatedAmount = " The amount to be paid is negotiated by the board."
  clauseExplanations: array[bigClubRelease .. freeOnExpiry, tuple[title, text: string]] = [
    ("Big-Club Release Clause", "If a club of significantly higher stature makes an approach for " &
     "the player, he is entitled to be released from his contract. This clause does not apply " &
     "during the first year of the contract."),
    ("Relegation Release Clause",
     "If the club is relegated, the player is released from his contract."),
    ("Non-Promotion Release Clause",
     "If the club fails to win promotion, the player is released from his contract."),
    ("Free Transfer On Expiry",
     "The player is entitled to a free transfer at the end of his contract.")]

proc explain(display: Display; view: ContractView; number: int) =
  ## Say what a bonus or a clause means that was clicked.
  proc tell(title, text: string) = display.tell(Message(team: view.club, title: title, text: text))
  for bonus, (title, text) in bonusExplanations:
    if number == firstBonusTarget + ord(bonus): tell(title, text & negotiatedAmount)
  for clause, (title, text) in clauseExplanations:
    if number == firstClauseTarget + ord(clause): tell(title, text)

func nextWage(wage, step: float): float =
  ## The next one that is easy to name, in the direction of a step. A wage is rounded as if it were
  ## a thousand times as much.
  var exact = wage
  result = wage
  while result == wage:
    exact += step
    result = roundDown(exact * 1000) * 0.001

func turnWage(view: ContractView; change: StepperChange; priceLevel: float): float =
  ## The wage after a click.
  let old = view.offered.wage
  let chosen = case change
    of less: nextWage(old, -priceLevel)
    of more: nextWage(old, priceLevel)
    of startAgain: view.demanded.wage
  min(max(chosen, leastWage * priceLevel), view.mostWage)

func turnYear(view: ContractView; change: StepperChange; today: Date): int =
  ## The year in which the contract is to end, after a click.
  let old = view.offered.ends.get.year
  let chosen = case change
    of less: old - 1
    of more: old + 1
    of startAgain: view.demanded.ends.get.year
  clamp(chosen, today.year + 1, today.year + mostYears)

proc begin(office: TransferOffice; id: PlayerId; club: ClubId; isNewClub: bool): ContractView =
  ## What is on the page at first: all that the player wants, if the board allows that.
  let usual = roundDown(office.limitWage(club, id))
  let demanded = office.demandContract(id, club, isNewClub)
  let standing = office.findStanding(club, withFunds = false)
  result = ContractView(player: id, club: club, isNewClub: isNewClub, demanded: demanded,
                        offered: demanded)
  result.mostWage = limitWage(usual, demanded.wage, office.countFunds(club), standing,
                              office.readPriceLevel)
  result.offered.wage = min(demanded.wage, result.mostWage)

proc change(display: Display; game: Game; view: var ContractView; number: int;
            priceLevel: float): bool =
  ## Follow a click on the buttons for the wage and the end. False if it was somewhere else.
  template showChange(stepper: Stepper; place, chosen: untyped) =
    let value = chosen
    if value != place:
      place = value
      display.change(newAmountPart(display.lettering, game, view, stepper))
  let wageChange = wageStepper.findChange(number)
  let endChange = endStepper.findChange(number)
  if wageChange.isSome:
    showChange(wageStepper, view.offered.wage, view.turnWage(wageChange.get, priceLevel))
  if endChange.isSome:
    showChange(endStepper, view.offered.ends.get.year,
               view.turnYear(endChange.get, game.today.get))
  wageChange.isSome or endChange.isSome

proc isSureToCancel(display: Display; game: Game; view: ContractView; kind: OfferKind): bool =
  ## Without a contract, nothing comes of a transfer.
  let name = game.players[view.player].fullName
  let consequence = case kind
    of stayingPlayer: return true
    of boughtPlayer: name & "'s transfer will not go ahead."
    of exchangedPlayer: name & " will be removed from the part-exchange deal."
  display.confirm(Message(team: view.club, title: "Cancel Contract Offer",
    text: "If you cancel the offer of a contract, " & consequence &
      " >Cancel the contract offer ?"))

proc offerContract*(display: Display; office: TransferOffice; id: PlayerId; club: ClubId;
                    kind: OfferKind): Option[Contract] =
  ## What the manager of a club offers a player, or none.
  let game = office.readGame
  let priceLevel = office.readPriceLevel
  var view = office.begin(id, club, isNewClub = kind != stayingPlayer)
  while true:
    display.show(contractPage(display.lettering, game, view))
    var number = display.ask
    while display.change(game, view, number, priceLevel) or
        number == firstPartTarget + ord(view.part):
      number = display.ask
    if number == offerTarget: return some(view.offered)
    if number == doneTarget and display.isSureToCancel(game, view, kind): return none(Contract)
    for part in ContractPart:
      if number == firstPartTarget + ord(part): view.part = part
    display.explain(view, number)
