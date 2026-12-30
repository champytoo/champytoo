## How a world lends its game to the rules, what is written down when a player moves, and the news
## that waits until the rules are done.

import std/sequtils
import ../sim/[bugs, random, teams]
import ../sim/transfers/[market, moves, wages]
import ../ui/[display, player_news]
import worlds

# --- Lent game ---
# The rules of a match and those of the market keep the game with what they work out, and it would
# take long to copy it. So they borrow it from the world, which has none until they are done. They
# look for everybody in the list of its players, also for the guests of `guests.nim`, who are not
# there. These get a seat behind the others for as long as that takes.

const
  mostGuests* = 40 ## of one team
  guestRoom* = 2 * mostGuests ## for both teams of a match

func seat*(game: var Game; guest: Guest) =
  ## Put a guest behind all others in the list of a game.
  if game.players.len <= int(guest.id): game.players.grow(int(guest.id) + 1, guestRoom)
  game.players[guest.id] = guest.player

func seatGuests(world: World; game: var Game) =
  ## Put all there who are guests now.
  for guest in world.guests: game.seat(guest)

func keepGuests(world: World; game: var Game) =
  ## Note what has changed of the guests in the list of a game, and take them off it.
  if world.guests.len == 0: return
  for guest in world.guests.mitems:
    if int(guest.id) < game.players.len: guest.player = game.players[guest.id]
  game.players.items.setLen(world.playerAnnals.len)

func lendGame*(world: World): Game =
  ## Give rules the game, with all who are guests now. Until `takeBackGame` nobody else can borrow
  ## it.
  world.needGame
  result = move world.game
  world.seatGuests(result)

func takeBackGame*(world: World; game: var Game) =
  ## Get the game back from the rules, as they have changed it.
  doAssert world.isLent or world.clubAnnals.len == 0, "The game was taken back before."
  world.game = move game
  world.keepGuests(world.game)

# --- Bookkeeping ---
# What is written down when a player moves: his career, those of managers and the transfers.

type TellMove = proc (market: var Market; news: MoveNews; random: var Random) {.
  noSideEffect, gcsafe.} ## Let people read about it.

func fixturesOn*(world: World): FixturesOn =
  ## The matches of a day, for the rules that ask for them.
  result = proc (date: Date; club: Option[ClubId]): seq[Fixture] =
    world.calendar.fixturesOn(date, club)

func leagueDays*(world: World): LeagueDays =
  ## What a day is to a division, for the same rules.
  result = proc (date: Date; division: CompetitionId): LeagueUse =
    world.calendar.useOf(date, division)

func findStanding*(world: World; club: ClubId): Option[TablePlace] =
  ## Where a club is in the table of its division, and where its board expects it.
  let division = world.game.clubs[club].division
  if division.isNone: return
  let campaign {.cursor.} = world.campaigns[division.get]
  let found = campaign.findPlace(club)
  if found.isNone: return
  let table {.cursor.} = campaign.tables[found.get.group]
  let annals {.cursor.} = world.clubAnnals[club]
  some(TablePlace(matches: table.matches, played: table.lines[found.get.place].played,
                  place: found.get.place, expected: annals.expectedPlaces[int(division.get)]))

template withMarket*(world: World; market, action: untyped) =
  ## Let rules change the `market`. It borrows the game for as long as that takes, so look for it in
  ## `market.game`.
  block:
    var market {.inject.} = openMarket(world.lendGame, world.fixturesOn)
    market.deals = move world.deals
    try: action
    finally:
      world.takeBackGame(market.game)
      world.deals = move market.deals

func noteInCareer*(world: World; game: Game; team: ClubId; note: CareerNote) =
  ## Write something down about whoever manages a team now, if anybody does.
  let manager = game.clubs[team].manager
  if manager.isNone: return
  var dated = note
  dated.team = some(team)
  dated.date = game.today.get
  dated.season = game.seasonsBegun
  world.managerNotes[manager.get].insert dated

func noteSeason*(career: var Career; game: Game; player: Player; arrival = none(Arrival)) =
  ## Write down what a player has done where he is, if that is a real club.
  if game.isReal(player.playsFor): career.noteSeason(player, game.season, arrival)

func noteSeason(world: World; game: Game; id: PlayerId; arrival = none(Arrival)) =
  world.playerAnnals[id].career.noteSeason(game, game.players[id], arrival)

func careerNow*(world: World; id: PlayerId): Career =
  ## The career of a player, with this season so far. That is not written down yet.
  result = world.playerAnnals[id].career
  result.noteSeason(world.game, world.game.players[id])

func findCups(world: World; game: Game; club: ClubId): EuropeanCups =
  ## The European cups that a club is still in.
  result = {}
  for id, competition in game.competitions:
    if competition.kind == european and int(id) <= high(Eligibilities) and
        world.campaigns[id].hasInRound(club, competition):
      result.incl int(id)

func tellManagers(world: World; market: Market; transfer: Transfer;
                  directions: set[Direction]) =
  let player {.cursor.} = market.player(transfer.player)
  func note(event: CareerEvent; club: ClubId): CareerNote =
    CareerNote(event: event, deal: career_notes.Deal(
      firstName: player.firstName, secondName: player.secondName, club: club,
      arrival: Arrival(kind: transfer.kind, fee: transfer.fee, isByTribunal: transfer.isByTribunal,
                       exchanges: transfer.exchanges)))
  if playersOut in directions:
    world.noteInCareer(market.game, transfer.oldClub, note(soldPlayer, transfer.newClub))
  if playersIn in directions:
    world.noteInCareer(market.game, transfer.newClub, note(signedPlayer, transfer.oldClub))

func namesOf*(world: World; player: Player): PlayerNames =
  ## Where the names of a player are in the book of names. As in the original, those of somebody
  ## from another country will do.
  (world.names.findAny(player.firstName, firstNames).get,
   world.names.findAny(player.secondName, familyNames).get)

func forgetMonth(world: World; month: int) =
  ## Take the transfers of a month off the list. The last ones come in their places. Like the
  ## original, this does not look whether these are of that month too.
  var number = 0
  var left = world.transfers.len
  while number < world.transfers.len:
    if world.transfers[number].date.month == month:
      dec left
      world.transfers[number] = world.transfers[left]
    inc number
  world.transfers.setLen(left)

template putAside(world: World; game: Game; isOver: untyped) =
  ## Put the transfers for which this is so to those of the past; `it` is each of them.
  for it {.inject.} in world.transfers:
    if isOver: world.pastTransfers.add game.remember(it)
  world.transfers.keepItIf(not isOver)

func beginMonth*(world: World; today: Date; kept: set[Bug]) =
  ## Put the transfers of this month a year ago aside. With `lostTransfers` they are forgotten.
  if lostTransfers in kept: world.forgetMonth(today.month)
  else: world.putAside(world.game, it.date.year < today.year and it.date.month <= today.month)

func listTransfers*(world: World): seq[PastTransfer] =
  ## All of the game.
  result = @[]
  for past in world.pastTransfers: result.add past
  for transfer in world.transfers: result.add world.game.remember(transfer)

func letGo*(world: World; players: seq[PlayerId]) =
  ## Some are not in the game any more, and their places are for others. The reports of matches keep
  ## their names, but these do not lead to anybody.
  template before: untyped = world.reportsBefore
  for id in players:
    if before.len <= int(id): before.items.setLen(int(id) + 1)
    before[id] = world.reports.len
  for shirts in world.current.names.mitems:
    for name in shirts.mitems:
      if name.player.isSome and name.player.get in players: name.player = none(PlayerId)

func readReport*(world: World; number: int): MatchReport =
  ## The report with this number. Its names do not lead to those who have taken the numbers of
  ## others since then.
  result = world.reports[number - 1]
  for shirts in result.names.mitems:
    for name in shirts.mitems:
      if name.player.isSome and int(name.player.get) < world.reportsBefore.len and
          number <= world.reportsBefore[name.player.get]: name.player = none(PlayerId)

func closeTransfers*(world: World; game: Game; player: PlayerId; kept: set[Bug]) =
  ## Put all transfers of a player who leaves the game to those of the past, as others get his
  ## number. With `lostTransfers` they are forgotten, and the last one comes to each free place. The
  ## game may be lent, so the world does not have it.
  if lostTransfers notin kept:
    world.putAside(game, it.player == player)
    return
  var number = 0
  while number < world.transfers.len:
    if world.transfers[number].player == player: world.transfers.del(number)
    else: inc number

func openBooks*(world: World; marksExchanges: bool; tell: TellMove): Books =
  ## What the rules of the market call to have a move written down. `tell` lets people read about
  ## it, and can be nil where the rules have nothing to tell.
  Books(
    marksExchanges: marksExchanges,
    openCareer: proc (market: var Market; id: PlayerId) = world.noteSeason(market.game, id),
    noteTeam: proc (market: var Market; id: PlayerId; team: ClubId; arrival: Option[Arrival]) =
      world.noteSeason(market.game, id, arrival)
      market.game.players[id].season =
        world.playerAnnals[id].career.sumSeason(market.game.season, [team]),
    closeCareer: proc (id: PlayerId) = discard, # it was changed where it is
    readNames: proc (market: Market; id: PlayerId): PlayerNames =
      world.namesOf(market.player(id)),
    findCups: proc (market: Market; club: ClubId): EuropeanCups =
      world.findCups(market.game, club),
    readEligibilities: proc (id: PlayerId): Eligibilities = world.playerAnnals[id].eligibilities,
    storeEligibilities: proc (id: PlayerId; own: Eligibilities) =
      world.playerAnnals[id].eligibilities = own,
    listTransfer: proc (market: Market; transfer: Transfer) = (world.transfers.add transfer),
    tellManagers: proc (market: Market; transfer: Transfer; names: PlayerNames;
                        directions: set[Direction]) =
      world.tellManagers(market, transfer, directions),
    tell: tell)

# --- News ---
# Pages that the rules have for people, kept until the rules are done. Then whoever reads them can
# look at everything as it is.

type News* = ref object
  messages: seq[Message]

func add*(news: News; message: Message) = news.messages.add message

func tellMoves*(news: News): TellMove =
  ## Keep what the rules of the market tell.
  result = proc (market: var Market; move: MoveNews; random: var Random) =
    news.add market.game.describeMove(move)

proc show*(news: News; display: Display) =
  ## Let everything be read, and forget it.
  let messages = move news.messages
  for message in messages: display.tell(message)
