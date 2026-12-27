## The menu of transfers, and a list of them with the buttons to turn its pages.

import std/strutils
import ../sim/[games, transfers]
import bars, menu, money, names, page

type
  ShownClubs* = enum
    ## What a list says about the clubs of a transfer.
    bothClubs, onlyOldClub, onlyNewClub
  TransferView* = object
    ## A list, and what stands around it.
    title*, subtitle*: string
    colors*: Colors ## of the title
    buttons*: seq[string] ## above the list; their targets have the numbers from 0
    buttonsWidth*: int ## of all together
    transfers*: seq[Transfer]
    clubs*: ShownClubs

const
  rows = 12
  listArea = area(20, 120, 601, 301)
  listMargin = 2
  columnWeights = [6, 14, 16, 6] ## date, player, clubs and fee
  buttonsArea = area(0, 57, 0, 21)
  firstPlayerTarget = 10

  monthNames = ["January", "February", "March", "April", "May", "June", "July", "August",
                "September", "October", "November", "December"]
  pageNames: array[TransferPage, string] = [
    "Player Search", "View Shortlist", "Latest Transfers", "British Transfers",
    "Italian Transfers", "German Transfers", "French Transfers", "Spanish Transfers",
    "Dutch Transfers", "Belgian Transfers", "Portuguese Transfers", "Other Transfers",
    "Players Released"]

func name*(page: TransferPage): string = pageNames[page]
  ## What the menu calls a page.

func transferMenuPage*(lettering: Lettering; game: Game): Page =
  ## The menu, where the target of each page has its place in `TransferPage` as its number.
  var items: seq[MenuItem]
  for page in TransferPage:
    if game.isOffered(page): items.add MenuItem(text: page.name, number: ord(page))
  menuPage(lettering, "Player Search & Transfers", items, game.today, game.weekday)

func twoDigits(number: int): string = align($number, 2, '0')

func describe*(month: CalendarMonth): string =
  ## A month as a title, such as `March '98`.
  monthNames[month.month - 1] & " '" & twoDigits(month.year mod 100)

func describeSeason*(year: int): string =
  ## A season by the year that it began in, such as `1997/8`.
  $year & "/" & $((year + 1) mod 10)

func describe(date: Date): string =
  ## The day of a transfer, such as `02.08.97`.
  twoDigits(date.day) & "." & twoDigits(date.month) & "." & twoDigits(date.year mod 100)

func describeFee(transfer: Transfer): string =
  ## What was paid. `T` is for a tribunal, and `px` for a player in exchange.
  case transfer.kind
  of onLoan: "Loan"
  of withoutFee: "Free"
  of asPlayerManager: "P/Mg"
  of unlisted, listed, onRequest, contractEnding:
    describePrice(transfer.fee) & (if transfer.isByTribunal: "T" else: "") &
      (if transfer.hasExchange: " px" else: "")

func describeClubs(game: Game; transfer: Transfer; clubs: ShownClubs): string =
  let oldName = game.clubs[transfer.oldClub].englishShortName
  let newName = game.clubs[transfer.newClub].englishShortName
  case clubs
  of bothClubs: oldName & " to " & newName
  of onlyOldClub: "From " & oldName
  of onlyNewClub: "To " & newName

func pageCount*(view: TransferView): int = (view.transfers.len + rows - 1) div rows
  ## How many pages the list needs.

func previousTarget*(view: TransferView): int = view.buttons.len
  ## The number of the button for the page before.

func nextTarget*(view: TransferView): int = view.buttons.len + 1

func addTransfer(page: var Page; game: Game; transfer: Transfer; clubs: ShownClubs; number: int;
                 areas: seq[Area]) =
  ## One line of the list. A click on the name leads to the player.
  let (dateArea, playerArea, clubsArea, feeArea) = (areas[0], areas[1], areas[2], areas[3])
  page.addBox(dateArea, box(darkBlue))
  page.writeCentered(dateArea, [transfer.date.describe], style(small, cyan).onBox(darkBlue))
  page.addTarget(number, playerArea, player = some(transfer.player))
  page.writeLeft(playerArea, " " & game.players[transfer.player].fullName, style(large, silver))
  page.writeLeft(clubsArea, " " & game.describeClubs(transfer, clubs), style(medium, lightCyan))
  page.writeLeft(feeArea, " " & transfer.describeFee, style(medium, orange))

func addList(page: var Page; game: Game; view: TransferView; shown: int) =
  ## The transfers on one page of the list.
  page.addShade(listArea)
  let inner = area(listArea.x + listMargin, listArea.y + listMargin,
                   listArea.width - 2 * listMargin, listArea.height - 2 * listMargin)
  let lines = inner.rows(rows + 1)
  let first = (shown - 1) * rows
  for row in 0 ..< min(rows, view.transfers.len - first):
    var line = lines[row]
    line.y += lines[0].height div 2
    page.addTransfer(game, view.transfers[first + row], view.clubs, firstPlayerTarget + row,
                     line.columns(columnWeights))

func transferListPage*(lettering: Lettering; game: Game; view: TransferView; shown: int): Page =
  ## The page of a list with the number `shown`, from 1.
  result = newPage(lettering)
  result.addTitle(view.title, view.colors)
  result.addSubtitle(view.subtitle)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if view.pageCount > 1: result.addPageCount(shown, view.pageCount)
  if view.buttons.len > 0:
    var buttons: seq[BarButton]
    for number, text in view.buttons: buttons.add barButton(some(number), @[text], tiny)
    var bar = buttonsArea
    bar.width = view.buttonsWidth
    result.addBar(bar, buttons)
  result.addList(game, view, shown)
  result.addBottom(view.previousTarget, view.nextTarget)
