## The page for offering a player a contract, in three parts.

import std/[options, sequtils, strutils]
import ../sim/games
import bars, money, months, names, page, paragraphs, stepper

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
  wageStepper* = Stepper(label: "Weekly Wage", first: 10, room: 6)
  endStepper* = Stepper(label: "Contract Expires", first: 13, room: 6, keptPart: 1)
  firstBonusTarget* = 20
  firstClauseTarget* = 30
  firstPartTarget* = 40
  offerTarget* = 50

  factfileArea = area(0, 57, 101, 21)
  dialogArea = area(20, 120, 601, 270)
  rowCount = 11
  wordsArea = area(30, 130, 580, 23) ## of the first row
  labelWeights = [9, 6, 6, 6]
  partsArea = area(10, 414, 621, 31)
  bottomWeights = [1, 4]
  textStyle = style(large, silver)
  itemStyle = style(large, gold)
  partTexts: array[ContractPart, seq[string]] = [
    @["Basic", "Details"], @["Performance", "Bonuses"], @["Contract", "Clauses"]]
  bonusTexts: array[Bonus, string] = [
    "a win bonus", "a goal bonus", "a promotion bonus", "a domestic trophy bonus",
    "a European trophy bonus"]
  clauseTexts: array[ReleaseClause, string] = [
    "a big-club release clause", "a relegation release clause",
    "a non-promotion release clause", "a free transfer on expiry",
    "a management job release clause"]

func dialogRow(row: int): Area = dialogArea.inside(2).rows(rowCount)[row]

func addTerms(page: var Page; game: Game; view: ContractView): int =
  ## What the player and the board want. Returns how many rows that takes.
  let ends = view.demanded.ends.get
  page.addParagraphs(wordsArea, game.players[view.player].fullName &
    (if view.isNewClub: " wants at least " else: " expects ") &
    describeAmount(view.demanded.wage) & " p/w until " & describeMonth(ends.month, ends.year) &
    " including all signing on fees. >For this deal, the board will allow wages up to " &
    describeAmount(view.mostWage) & " p/w. >Contract length can range from 1-8 years.", textStyle)

func describeEnd(view: ContractView): string =
  ## All contracts end in June.
  shortenMonth(6, view.offered.ends.get.year)

func addBasics(page: var Page; game: Game; view: ContractView) =
  ## How much he gets, and how long.
  let rows = page.addTerms(game, view)
  func addRow(page: var Page; row: int; stepper: Stepper; amount: string) =
    let area = dialogRow(row)
    page.addStepper(area, area.columns(labelWeights)[0], stepper, amount)
  page.addRow(rows, wageStepper, describeAmount(view.offered.wage))
  page.addRow(rows + 1, endStepper, view.describeEnd)

func addItems(page: var Page; title, nothing: string; items: seq[(int, string)]) =
  ## A list whose entries can be clicked, or a text that says that it is empty.
  let rows = page.addParagraphs(wordsArea, title, textStyle)
  for i, (target, text) in items:
    page.writeLeft(dialogRow(rows + i),
                   if i == 0: " " & text.capitalizeAscii else: " + " & text, itemStyle)
    page.addTarget(target, dialogRow(rows + i))
  if items.len == 0: page.writeLeft(dialogRow(rows), nothing, itemStyle)

func addPart(page: var Page; game: Game; view: ContractView) =
  let name = game.players[view.player].fullName
  case view.part
  of basicDetails: page.addBasics(game, view)
  of performanceBonuses:
    page.addItems(name & " wants the following bonuses :-", " No bonuses wanted",
                  view.demanded.bonuses.toSeq.mapIt((firstBonusTarget + ord(it), bonusTexts[it])))
  of contractClauses:
    page.addItems(name & " wants the following clauses :-", " No clauses wanted",
                  view.demanded.clauses.toSeq.mapIt((firstClauseTarget + ord(it),
                                                     clauseTexts[it])))

func partButton(part, shown: ContractPart): BarButton =
  barButton(some(firstPartTarget + ord(part)), partTexts[part], tiny,
            if part == shown: softYellow else: silver, if part == shown: darkGray else: gray)

func contractPage*(lettering: Lettering; game: Game; view: ContractView): Page =
  template club: untyped = game.clubs[view.club]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(game.players[view.player].secondName & "'s Contract")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  result.addButton(factfileArea, ["Factfile"], some(factfileTarget), style(tiny, white), box(gray),
                   player = some(view.player))
  result.addShade(dialogArea)
  result.addPart(game, view)
  result.addBar(partsArea, ContractPart.toSeq.mapIt(partButton(it, view.part)))
  result.addBar(bottomBar, [barButton(some(offerTarget), @["Offer", "Contract"], tiny),
                            barButton(some(doneTarget), @["Cancel"], large)], bottomWeights)

func newAmountPart*(lettering: Lettering; game: Game; view: ContractView;
                    stepper: Stepper): Page =
  ## The wage or the end alone, for the page that is there.
  var measured = newPage(lettering)
  let rows = measured.addTerms(game, view)
  result = newPage(lettering)
  if stepper == wageStepper:
    result.showAmount(dialogRow(rows), stepper, describeAmount(view.offered.wage))
  else: result.showAmount(dialogRow(rows + 1), stepper, view.describeEnd)
