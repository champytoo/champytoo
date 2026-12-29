## The page for offering a player a contract, in three parts.

import std/[options, sequtils, unicode]
import ../sim/games
import languages, names, page, page_parts, wording
from player import bonusTexts, clauseTexts

type
  ContractPart* = enum
    basicDetails, performanceBonuses, contractClauses
  ContractView* = object
    player*: PlayerId
    club*: ClubId ## that makes the offer
    isNewClub*: bool ## for him
    demanded*, offered*: Contract
    mostWage*: float ## that the board allows
    part*: ContractPart

const
  factfileTarget* = 0
  wageStepper* = Stepper(label: english"Weekly Wage", first: 10, room: 6)
  endStepper* = Stepper(label: english"Contract Expires", first: 13, room: 6, keptPart: 1)
  firstBonusTarget* = 20
  firstClauseTarget* = 30
  firstPartTarget* = 40
  offerTarget* = 50

  contractDialog = Dialog(area: area(20, 120, 601, 270), rowCount: 11)
  labelWeights = [9, 6, 6, 6]
  partsArea = area(10, 414, 621, 31)
  bottomWeights = [1, 4]
  itemStyle = style(large, gold)
  partTexts: array[ContractPart, Text] = [
    english"Basic Details", english"Performance Bonuses", english"Contract Clauses"]

func addTerms(page: var Page; game: Game; view: ContractView): int =
  ## What the player and the board want. Returns how many rows that takes.
  let ends = view.demanded.ends.get
  let (name, wage) = (game.players[view.player].fullName, describeAmount(view.demanded.wage))
  let month = describeMonth(ends.month, ends.year)
  let demand = if view.isNewClub:
                 tr("{name} wants at least {wage} p/w until {month} including all signing on fees.",
                    name = name, wage = wage, month = month)
               else: tr("{name} expects {wage} p/w until {month} including all signing on fees.",
                        name = name, wage = wage, month = month)
  let limit = tr("For this deal, the board will allow wages up to {wage} p/w.",
                 wage = describeAmount(view.mostWage))
  page.addDialog(contractDialog, demand & " >" & limit & " >" &
                 tr"Contract length can range from 1-8 years.")

func describeEnd(view: ContractView): string =
  ## All contracts end in June.
  shortenMonth(6, view.offered.ends.get.year)

func addBasics(page: var Page; game: Game; view: ContractView) =
  ## How much he gets, and how long.
  let rows = page.addTerms(game, view)
  func addRow(page: var Page; row: int; stepper: Stepper; amount: string) =
    let area = contractDialog.row(row)
    page.addStepper(area, area.columns(labelWeights)[0], stepper, amount)
  page.addRow(rows, wageStepper, describeAmount(view.offered.wage))
  page.addRow(rows + 1, endStepper, view.describeEnd)

func addItems(page: var Page; title, nothing: string; items: seq[(int, string)]) =
  ## A list whose entries can be clicked, or a text that says that it is empty.
  let rows = page.addDialog(contractDialog, title)
  for i, (target, text) in items:
    page.writeLeft(contractDialog.row(rows + i),
                   if i == 0: " " & text.capitalize else: " + " & text, itemStyle)
    page.addTarget(target, contractDialog.row(rows + i))
  if items.len == 0: page.writeLeft(contractDialog.row(rows), " " & nothing, itemStyle)

func name(clause: ReleaseClause): string =
  ## The original has another name for one of them here than on the player's page.
  if clause == managementRelease: tr"a management job release clause" else: clauseTexts[clause].tr

func addPart(page: var Page; game: Game; view: ContractView) =
  let name = game.players[view.player].fullName
  case view.part
  of basicDetails: page.addBasics(game, view)
  of performanceBonuses:
    page.addItems(tr("{name} wants the following bonuses :-", name = name),
                  tr"No bonuses wanted",
                  view.demanded.bonuses.toSeq.mapIt((firstBonusTarget + ord(it),
                                                     bonusTexts[it].tr)))
  of contractClauses:
    page.addItems(tr("{name} wants the following clauses :-", name = name),
                  tr"No clauses wanted",
                  view.demanded.clauses.toSeq.mapIt((firstClauseTarget + ord(it), it.name)))

func contractPage*(lettering: Lettering; game: Game; view: ContractView): Page =
  result = clubPage(lettering, game, view.club,
                    tr("{name}'s Contract", name = game.players[view.player].secondName))
  result.opening.start = some(wageStepper.first)
  result.addFactfile(factfileTarget, view.player)
  result.addPart(game, view)
  let parts = ContractPart.toSeq.mapIt((firstPartTarget + ord(it), partTexts[it].tr.inRows))
  result.addTabs(partsArea, parts, firstPartTarget + ord(view.part))
  result.letTurnTabs(parts.mapIt(it[0]), firstPartTarget + ord(view.part))
  result.addBar(bottomBar, [barButton(some(offerTarget), tr"Offer Contract".inRows, tiny),
                            cancelButton], bottomWeights)
  result.back = some(doneTarget)

func newAmountPart*(lettering: Lettering; game: Game; view: ContractView;
                    stepper: Stepper): Page =
  ## The wage or the end alone, for the page that is there.
  var measured = newPage(lettering)
  let rows = measured.addTerms(game, view)
  result = newPage(lettering)
  if stepper.first == wageStepper.first:
    result.showAmount(contractDialog.row(rows), stepper, describeAmount(view.offered.wage))
  else: result.showAmount(contractDialog.row(rows + 1), stepper, view.describeEnd)
