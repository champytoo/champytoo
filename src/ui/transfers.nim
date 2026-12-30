## The menu of transfers, and a list of them with the buttons to turn its pages.

import std/[options, strutils]
import ../sim/games
import ../sim/players/careers
import ../sim/transfers/transfers
import languages, list_pages, names, page, page_parts, wording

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
    transfers*: seq[PastTransfer]
    clubs*: ShownClubs

const
  columnWeights = [6, 14, 16, 6] ## date, player, clubs and fee
  buttonsArea = area(0, 57, 0, 21)
  firstPlayerTarget = 10

  pageNames: array[TransferPage, Text] = [
    english"Player Search", english"View Shortlist", english"Latest Transfers",
    english"British Transfers", english"Italian Transfers", english"German Transfers",
    english"French Transfers", english"Spanish Transfers", english"Dutch Transfers",
    english"Belgian Transfers", english"Portuguese Transfers", english"Other Transfers",
    english"Players Released"]

func name*(page: TransferPage): string = pageNames[page].tr
  ## What the menu calls a page.

func transferMenuPage*(lettering: Lettering; game: Game): Page =
  ## The menu, where the target of each page has its place in `TransferPage` as its number.
  var items: seq[MenuItem]
  for page in TransferPage:
    if game.isOffered(page): items.add MenuItem(text: page.name, number: ord(page))
  menuPage(lettering, game, Menu(title: tr"Player Search & Transfers", items: items))

func twoDigits(number: int): string = align($number, 2, '0')

func describe*(month: CalendarMonth): string =
  ## A month as a title, such as `March '98`.
  describeMonth(month.month, month.year)

func describe(date: Date): string =
  ## The day of a transfer, such as `02.08.97`.
  twoDigits(date.day) & "." & twoDigits(date.month) & "." & twoDigits(date.year mod 100)

func describeFee*(transfer: Transfer | Arrival;
                  exchangeMark = tr("px", context = "a player is a part of the price")): string =
  ## What was paid. `T` is for a tribunal, and the mark for a player in exchange.
  case transfer.kind
  of onLoan: tr("Loan", context = "what a player costs")
  of withoutFee: tr("Free", context = "what a player costs")
  of asPlayerManager: tr("P/Mg", context = "he comes as player-manager")
  of unlisted, listed, onRequest, contractEnding:
    describePrice(transfer.fee) & (if transfer.isByTribunal: "T" else: "") &
      (if transfer.exchanges > 0: " " & exchangeMark else: "")

func describeClubs(game: Game; transfer: Transfer; clubs: ShownClubs): string =
  let oldName = game.clubs[transfer.oldClub].englishShortName
  let newName = game.clubs[transfer.newClub].englishShortName
  case clubs
  of bothClubs: tr("{oldClub} to {newClub}", oldClub = oldName, newClub = newName)
  of onlyOldClub: tr("From {club}", club = oldName)
  of onlyNewClub: tr("To {club}", club = newName)

func pageCount*(view: TransferView): int = view.transfers.len.countPages
  ## How many pages the list needs.

func previousTarget*(view: TransferView): int = view.buttons.len
  ## The number of the button for the page before.

func nextTarget*(view: TransferView): int = view.buttons.len + 1

func addTransfer(page: var Page; game: Game; past: PastTransfer; clubs: ShownClubs; number: int;
                 areas: seq[Area]) =
  ## One line of the list. A click on the name leads to the player, if he is still in the game.
  template transfer: untyped = past.transfer
  let (dateArea, playerArea, clubsArea, feeArea) = (areas[0], areas[1], areas[2], areas[3])
  page.addNumber(dateArea, transfer.date.describe)
  let player = game.findPlayer(past)
  if player.isSome: page.addTarget(number, playerArea, player = player)
  page.writeLeft(playerArea, " " & past.fullName, style(large, silver))
  page.writeLeft(clubsArea, " " & game.describeClubs(transfer, clubs), style(medium, lightCyan))
  page.writeLeft(feeArea, " " & transfer.describeFee, style(medium, orange))

func addList(page: var Page; game: Game; view: TransferView; shown: int) =
  ## The transfers on one page of the list.
  page.addShade(listArea)
  let rows = Pages(shown: shown, count: view.pageCount).rowsShown(view.transfers.len)
  for i in rows:
    page.addTransfer(game, view.transfers[i], view.clubs, firstPlayerTarget + i - rows.a,
                     columnWeights.cells(i - rows.a))

func transferListPage*(lettering: Lettering; game: Game; view: TransferView; shown: int): Page =
  ## The page of a list with the number `shown`, from 1.
  result = newPage(lettering)
  result.addTitle(view.title, view.colors)
  result.addSubtitle(view.subtitle)
  result.addToday(game)
  result.addPageCount(shown, view.pageCount)
  if view.buttons.len > 0:
    var buttons: seq[BarButton]
    for number, text in view.buttons: buttons.add barButton(some(number), @[text], tiny)
    var bar = buttonsArea
    bar.width = view.buttonsWidth
    result.addBar(bar, buttons)
  result.addList(game, view, shown)
  result.addBottom(view.previousTarget, view.nextTarget)
  # A list without buttons comes by itself, and one goes on from there.
  if view.buttons.len > 0:
    for target in result.targets:
      if target.player.isSome:
        result.opening.start = some(target.number)
        break
