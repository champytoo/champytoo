## Which transfers a list has, and in which order.
##
## Those of the last twelve months are apart from the older ones, of which there are many.

import std/[math, sequtils]
import ../[clubs, games, lists, teams]

type
  TransferKind* = enum
    ## In what way a player changed clubs. The first ones cost a fee.
    unlisted ## his club had not offered him
    listed, onRequest
    onLoan ## he only plays there for a while
    withoutFee, contractEnding
    asPlayerManager ## he became the manager too
  Transfer* = object
    date*: Date
    player*: PlayerId
    oldClub*, newClub*: ClubId
    kind*: TransferKind
    fee*: float
    isByTribunal*: bool ## that set the fee
    exchanges*: int ## how many players were given for him too
  PastTransfer* = object
    ## A transfer that still says who it was about when he has long been gone.
    transfer*: Transfer
    firstName*, secondName*: string
    nation*: Option[ClubId] ## of the player
  TransferPage* = enum
    ## What the menu of transfers leads to.
    playerSearch, shortlist, latestTransfers, britishTransfers, italianTransfers, germanTransfers,
    frenchTransfers, spanishTransfers, dutchTransfers, belgianTransfers, portugueseTransfers
    otherTransfers ## those that have nothing to do with a league that is played
    releasedPlayers
  MonthlyList* = range[britishTransfers .. releasedPlayers]
    ## The lists that show one month at a time.
  CalendarMonth* = object
    year*, month*: int
  Span* = object
    ## The months or the seasons that can be looked at.
    first*, last*: int
  Direction* = enum
    playersIn, playersOut

const
  monthCount = 12
  countries: array[britishTransfers .. portugueseTransfers, set[Country]] = [
    {england, scotland}, {italy}, {germany}, {france}, {spain}, {netherlands}, {belgium},
    {portugal}] ## whose clubs and players each list is about

func isOffered*(game: Game; page: TransferPage): bool =
  ## Is it in the menu? A list of some countries is if one of them has a league that is played.
  case page
  of playerSearch, shortlist, latestTransfers, otherTransfers, releasedPlayers: true
  of britishTransfers .. portugueseTransfers:
    toSeq(countries[page]).anyIt(game.leagues[it].isPlayed)

func remember*(game: Game; transfer: Transfer): PastTransfer =
  ## With all that is only known as long as the player is in the game.
  template player: untyped = game.players[transfer.player]
  PastTransfer(transfer: transfer, firstName: player.firstName, secondName: player.secondName,
               nation: player.nation)

func findPlayer*(game: Game; past: PastTransfer): Option[PlayerId] =
  ## The one who moved, if he is still in the game. Else somebody with another name has his number.
  template player: untyped = game.players[past.transfer.player]
  if (player.firstName, player.secondName) == (past.firstName, past.secondName):
    some(past.transfer.player)
  else: none(PlayerId)

func belongsIn(game: Game; past: PastTransfer; list: MonthlyList): bool =
  ## Does a list have this transfer? What counts is where both clubs and the player are from.
  let isReleased = past.transfer.newClub in game.waysOut
  let nations = [game.clubs[past.transfer.oldClub].nation, game.clubs[past.transfer.newClub].nation,
                 past.nation].filterIt(it.isSome).mapIt(it.get)
  case list
  of releasedPlayers: isReleased
  of otherTransfers: not isReleased and not nations.anyIt(game.isPlayed(it))
  of britishTransfers .. portugueseTransfers:
    not isReleased and toSeq(countries[list]).anyIt(
      game.leagues[it].nations.anyIt(it in nations))

func areTied*(game: Game; one, other: ClubId): bool =
  ## Is one of them the reserve team of the other?
  game.clubs[one].reserves == some(other) or game.clubs[other].reserves == some(one)

func isWithinClub(game: Game; transfer: Transfer): bool =
  ## Did the player only move between a club and its reserves?
  game.areTied(transfer.oldClub, transfer.newClub)

func isDearer(one, other: PastTransfer): bool =
  ## Did one cost more? Among those without a fee, loans come last.
  one.transfer.fee > other.transfer.fee or
    one.transfer.fee == other.transfer.fee and one.transfer.kind > other.transfer.kind

func isIn(date: Date; month: CalendarMonth): bool =
  (date.year, date.month) == (month.year, month.month)

func listMonth*(game: Game; transfers: seq[PastTransfer]; list: MonthlyList; month: CalendarMonth;
                ofAnyYear = false): seq[PastTransfer] =
  ## Those of a list in a month, the dearest first.
  result = transfers.filterIt(
    (it.transfer.date.isIn(month) or ofAnyYear and it.transfer.date.month == month.month) and
    game.belongsIn(it, list) and not game.isWithinClub(it.transfer))
  case list
  of releasedPlayers: result.sortByWorth(result.mapIt(it.transfer.fee))
  of otherTransfers:
    result.sortByWorth(result.mapIt((it.transfer.fee, game.clubs[it.transfer.oldClub].standing)))
  of britishTransfers .. portugueseTransfers: result.sortBySwapping(isDearer)

func listLatest*(game: Game; transfers: seq[Transfer]): seq[PastTransfer] =
  ## Those since the player last went on, the dearest first; if there are none, the very last.
  result = transfers.filterIt((game.lastTurn.isNone or game.lastTurn.get <= it.date) and
                              not game.isWithinClub(it)).mapIt(game.remember(it))
  if result.len == 0 and transfers.len > 0 and not game.isWithinClub(transfers[^1]):
    result.add game.remember(transfers[^1])
  result.sortBySwapping(isDearer)

func listTeam*(transfers: seq[PastTransfer]; team: ClubId;
               direction: Direction): seq[PastTransfer] =
  ## Those who came to a team, or who left it; the latest first.
  func isLater(one, other: PastTransfer): bool = other.transfer.date < one.transfer.date
  result = transfers.filterIt(team == (case direction
                                       of playersIn: it.transfer.newClub
                                       of playersOut: it.transfer.oldClub))
  result.sortBySwapping(isLater)

# --- Months and seasons ---
# Which of them the player can look at, and which one comes next.

func turn*(span: Span; shown, step: int): int =
  ## The month or season after a step. After the last one comes the first again, but larger steps
  ## end there.
  let next = shown + step
  if next in span.first .. span.last: next
  elif abs(step) == 1: (if step > 0: span.first else: span.last)
  else: clamp(next, span.first, span.last)

func count*(month: CalendarMonth): int = month.year * monthCount + month.month - 1

func monthOf*(count: int): CalendarMonth =
  CalendarMonth(year: count div monthCount, month: count mod monthCount + 1)

func findMonths*(transfers: seq[PastTransfer]; today: Date): Span =
  ## The last twelve months, and those before them if there were transfers.
  result.last = count(CalendarMonth(year: today.year, month: today.month))
  result.first = result.last - monthCount + 1
  for past in transfers:
    let date = past.transfer.date
    result.first = min(result.first, count(CalendarMonth(year: date.year, month: date.month)))

func hasMoreThanAYear*(months: Span): bool = months.last - months.first >= monthCount

func findSeasons*(transfers: seq[PastTransfer]; today: Date): Span =
  ## This one, and those before it that had transfers.
  result.last = today.seasonOf
  result.first = result.last
  for past in transfers: result.first = min(result.first, past.transfer.date.seasonOf)

func turnMonthWrongly*(today, shown: CalendarMonth; step: int): CalendarMonth =
  ## The month before or after the one shown, among twelve; `step` is -1 or 1. After this month
  ## comes the next one of last year, but the original gives it this year, and counts on from there.
  result = CalendarMonth(month: floorMod(shown.month + step - 1, monthCount) + 1)
  if result.month == (if step < 0: today.month else: today.month + 1): result.year = today.year
  elif result.month == (if step < 0: monthCount else: 1): result.year = shown.year + step
  else: result.year = shown.year
