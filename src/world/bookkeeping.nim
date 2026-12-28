## What is written down when a player moves: his career, those of managers and the transfers.

import ../sim/[fee_records, market, moves, teams, wage_limits]
import guest_seats, worlds

type TellMove* = proc (market: var Market; news: MoveNews; random: var Random) {.
  noSideEffect, gcsafe.} ## Let people read about it.

const
  mostNotes = 500 ## in the career of a manager; what came before those is forgotten
  mostTransfers = 4000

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
  ## Let rules change the `market`. They have the whole game for as long as that takes, so it is not
  ## in its usual place. A team can have guests meanwhile.
  block:
    world.seatGuests(world.game)
    var market {.inject.} = openMarket(move world.game, world.fixturesOn)
    market.deals = move world.deals
    try: action
    finally:
      world.game = move market.game
      world.keepGuests(world.game)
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
  if world.managerNotes[manager.get].len > mostNotes:
    world.managerNotes[manager.get].setLen(mostNotes)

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
                  directions: set[transfers.Direction]) =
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

func forgetMonth*(world: World; month: int) =
  ## Take the transfers of a month off the list. The last ones come in their places.
  let transfers = world.transfers
  var kept = transfers.len
  for number, transfer in transfers:
    if transfer.date.month != month: continue
    dec kept
    world.transfers[number] = world.transfers[kept]
  world.transfers.setLen(kept)

func letGo*(world: World; players: set[int16]) =
  ## Some are not in the game any more, and their places are for others. The reports of matches keep
  ## their names, but these do not lead to anybody.
  func forget(names: var array[MatchSide, array[1 .. shirtCount, ReportedName]]) =
    for shirts in names.mitems:
      for name in shirts.mitems:
        if name.player.isSome and int16(name.player.get) in players: name.player = none(PlayerId)
  for report in world.reports.mitems: report.names.forget
  world.current.names.forget

func forgetTransfers*(world: World; player: PlayerId) =
  ## Take all transfers of a player off the list. The last one comes to each free place.
  var number = 0
  while number < world.transfers.len:
    if world.transfers[number].player == player: world.transfers.del(number)
    else: inc number

func listTransfer(world: World; transfer: Transfer): bool =
  result = world.transfers.len < mostTransfers
  if result: world.transfers.add transfer

func openBooks*(world: World; marksExchanges: bool; tell: TellMove): Books =
  ## All of it, for the rules of the market.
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
    listTransfer: proc (market: Market; transfer: Transfer): bool = world.listTransfer(transfer),
    tellManagers: proc (market: Market; transfer: Transfer; names: PlayerNames;
                        directions: set[transfers.Direction]) =
      world.tellManagers(market, transfer, directions),
    tell: tell)
