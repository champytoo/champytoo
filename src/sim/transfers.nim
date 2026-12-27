## Which transfers a list has, and in which order.
##
## The game keeps those of the last twelve months: when a month begins, the ones of a year ago go.

import std/[math, sequtils]
import clubs, games, swap_sorting, teams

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
    hasExchange*: bool ## another player was given for him too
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

func belongsIn(game: Game; transfer: Transfer; list: MonthlyList): bool =
  ## Does a list have this transfer? What counts is where both clubs and the player are from.
  let isReleased = transfer.newClub in game.waysOut
  let nations = [game.clubs[transfer.oldClub].nation, game.clubs[transfer.newClub].nation,
                 game.players[transfer.player].nation].filterIt(it.isSome).mapIt(it.get)
  case list
  of releasedPlayers: isReleased
  of otherTransfers: not isReleased and not nations.anyIt(game.isPlayed(it))
  of britishTransfers .. portugueseTransfers:
    not isReleased and toSeq(countries[list]).anyIt(
      game.leagues[it].nations.anyIt(it in nations))

func isWithinClub(game: Game; transfer: Transfer): bool =
  ## Did the player only move between a club and its reserves?
  some(transfer.oldClub) == game.clubs[transfer.newClub].reserves or
    some(transfer.newClub) == game.clubs[transfer.oldClub].reserves

func isDearer(one, other: Transfer): bool =
  ## Did one cost more? Among those without a fee, loans come last.
  one.fee > other.fee or one.fee == other.fee and one.kind > other.kind

func listMonth*(game: Game; transfers: seq[Transfer]; list: MonthlyList;
                month: int): seq[Transfer] =
  ## Those of a list in a month, the dearest first.
  func isBefore(one, other: Transfer): bool =
    func oldStanding(transfer: Transfer): int = game.clubs[transfer.oldClub].standing
    case list
    of releasedPlayers: one.fee > other.fee
    of otherTransfers:
      one.fee > other.fee or one.fee == other.fee and one.oldStanding > other.oldStanding
    of britishTransfers .. portugueseTransfers: one.isDearer(other)
  result = transfers.filterIt(it.date.month == month and game.belongsIn(it, list) and
                              not game.isWithinClub(it))
  result.sortBySwapping(isBefore)

func listLatest*(game: Game; transfers: seq[Transfer]): seq[Transfer] =
  ## Those since the player last went on, the dearest first; if there are none, the very last.
  result = transfers.filterIt((game.lastTurn.isNone or game.lastTurn.get <= it.date) and
                              not game.isWithinClub(it))
  if result.len == 0 and transfers.len > 0 and not game.isWithinClub(transfers[^1]):
    result.add transfers[^1]
  result.sortBySwapping(isDearer)

func listTeam*(transfers: seq[Transfer]; team: ClubId; direction: Direction): seq[Transfer] =
  ## Those who came to a team, or who left it; the latest first.
  func isLater(one, other: Transfer): bool = other.date < one.date
  result = transfers.filterIt(team == (case direction
                                       of playersIn: it.newClub
                                       of playersOut: it.oldClub))
  result.sortBySwapping(isLater)

func turnMonth*(today, shown: CalendarMonth; step: int; keepsWrongYear = false): CalendarMonth =
  ## The month before or after the one shown; `step` is -1 or 1. After this month comes the next one
  ## of last year. The original still gave it this year, and counted on from there.
  result = CalendarMonth(month: floorMod(shown.month + step - 1, monthCount) + 1)
  if not keepsWrongYear:
    result.year = if result.month <= today.month: today.year else: today.year - 1
  elif result.month == (if step < 0: today.month else: today.month + 1): result.year = today.year
  elif result.month == (if step < 0: monthCount else: 1): result.year = shown.year + step
  else: result.year = shown.year
