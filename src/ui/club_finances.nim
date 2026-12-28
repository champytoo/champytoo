## What a club has earned and spent.

import ../sim/games
import ../sim/clubs/club_history
import money, page

type LineKind = enum
  ## The lines of the list, from the top.
  headLine, incomeLine, ticketLine, gateLine, prizeLine, saleLine, otherIncomeLine,
  expenditureLine, wageLine, bonusLine, purchaseLine, otherCostLine, profitLine, balanceLine,
  emptyLine

const
  weights = [2, 1, 1, 1]
  indent = "  "
  times = ["This Month", "This Season", "Last Season"]
  names: array[LineKind, string] = [
    "", "Income", "Season Ticket Sales", "Gate Receipts", "TV Revenue/Prize Money", "Player Sales",
    "Other Income", "Expenditure", "Player Wages", "Player Bonuses", "Player Purchases",
    "Other Costs", "Profit", "Current Balance", ""]

func nameColor(kind: LineKind): PaletteColor =
  case kind
  of headLine, incomeLine, expenditureLine, emptyLine: silver
  of ticketLine .. otherIncomeLine, wageLine .. otherCostLine: gold
  of profitLine, balanceLine: lightCyan

func amountFor(accounts: Accounts; kind: LineKind): float =
  ## What a line says about a time. Costs count as less than nothing.
  case kind
  of headLine, incomeLine, expenditureLine, balanceLine, emptyLine: 0
  of ticketLine: accounts[seasonTickets]
  of gateLine: accounts[gateReceipts]
  of prizeLine: accounts[prizeMoney]
  of saleLine: accounts[playerSales]
  of otherIncomeLine: accounts[otherIncome]
  of wageLine: -accounts[playerWages]
  of bonusLine: -accounts[playerBonuses]
  of purchaseLine: -accounts[playerPurchases]
  of otherCostLine: -accounts[otherCosts]
  of profitLine: accounts.profit

func addHeads(page: var Page; columns: seq[Area]) =
  page.addPanel(columns[0])
  for i, time in times:
    page.addButton(columns[i + 1], [time], none(int), style(small, lightCyan), box(darkestBlue))

func amountColor(kind: LineKind; amount: float): PaletteColor =
  ## Red is for costs and losses.
  let isRed = kind in {wageLine .. otherCostLine} or
    kind in {profitLine, balanceLine} and amount < 0
  if isRed: paleRed else: silver

func addFinances*(page: var Page; club: Club; area: Area; isKnown: bool) =
  ## The accounts of this month and of two seasons. Nobody knows those of a club whose league is not
  ## played.
  let lines = area.rows(names.len)
  let accounts = [club.accounts, club.thisSeason, club.lastSeason]
  for kind, name in names:
    let columns = lines[ord(kind)].columns(weights)
    if kind == headLine:
      page.addHeads(columns)
      continue
    page.addPanel(columns[0])
    if name != "": page.writeLeft(columns[0], indent & name, style(small, kind.nameColor).onShade)
    for i, account in accounts:
      let amount = if kind != balanceLine: account.amountFor(kind)
                   elif i == 0: club.balance
                   else: 0
      page.addPanel(columns[i + 1])
      if isKnown and amount != 0:
        page.writeCentered(columns[i + 1], [describeMoney(amount)],
                           style(tiny, kind.amountColor(amount)).onShade)
