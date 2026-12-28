## The transfer market, kept up to date for the port's rules, which ask and change it all day long.

import std/options
import original_saves/[addresses, fixture_reader]
import sim/[bids, fixtures, games, market, moves, random, selling, shopping]
import computer, followed_game, live_books, live_deals, live_game, live_random, processor

const
  answerBidAt = 0x88884'u32 ## for a computer's club, and tell the people whom it concerns
  askHumanAt = 0x89200'u32
  neverSeen = -1

type LiveMarket* = ref object
  ## The market of the game in progress. It is open for the whole time, and only brought up to date.
  computer*: Computer
  followed: FollowedGame
  seenAt: int ## the turn of the computer when the market was last looked at
  market*: Market
  books*: Books
  movedPlayers: seq[PlayerId] ## since the market was last stored
  changedClubs: seq[ClubId]

proc store(live: LiveMarket; market: var Market; random: Random) =
  ## Let the original know what has changed.
  let memory = live.computer.memory
  live.followed.storeWishes(market.game)
  for id in live.movedPlayers: memory.writePlayer(id, market.game.players[id])
  for id in live.changedClubs: memory.writeClub(id, market.game.clubs[id])
  if live.movedPlayers.len > 0: memory.writeDearestTransfer(market.game.dearestTransfer)
  memory.writeDeals(market.deals)
  live.computer.memory.writeRandom(random)

proc watch(live: LiveMarket): Books =
  ## The books, which tell also who has moved.
  result = live.computer.openBooks
  let books = result
  result.openCareer = proc (market: var Market; id: PlayerId) =
    let player = market.player(id)
    {.cast(noSideEffect).}:
      live.movedPlayers.add id
      for club in [player.club, player.loanClub]:
        if club.isSome: live.changedClubs.add club.get
    books.openCareer(market, id)
  result.noteTeam = proc (market: var Market; id: PlayerId; team: ClubId;
                          arrival: Option[Arrival]) =
    {.cast(noSideEffect).}:
      live.changedClubs.add team
      if market.club(team).nation.isSome: live.changedClubs.add market.club(team).nation.get
    books.noteTeam(market, id, team, arrival)
  result.tell = proc (market: var Market; news: MoveNews; random: var Random) =
    # Whatever a page may read has to be as the rules have left it.
    {.cast(noSideEffect).}: live.store(market, random)
    books.tell(market, news, random)

proc followMarket*(computer: Computer): LiveMarket =
  ## A market that nobody has looked at yet. Its books know it, so it never leaves memory: take one
  ## for the whole game, not one for each page.
  result = LiveMarket(computer: computer, followed: computer.memory.followGame)
  result.books = result.watch

proc open*(live: LiveMarket) =
  ## Everybody as they are now. That takes no time if the program did nothing since the last look.
  let (memory, turn) = (live.computer.memory, live.computer.turns)
  if live.market.game.clubs.len != memory.count(clubTable):
    var game: Game
    live.followed.refresh(game)
    live.market = openMarket(game, proc (date: Date; club: Option[ClubId]): seq[Fixture] =
      memory.readFixtures(date, club), overflowsDemands = true)
  elif live.seenAt != turn:
    live.followed.refresh(live.market.game)
    live.market.lookAgain
  live.market.deals = memory.readDeals
  live.seenAt = turn

proc lookAgain*(live: LiveMarket) =
  ## The port has changed something in the game's memory without the program.
  live.seenAt = neverSeen

proc openLiveMarket*(computer: Computer): LiveMarket =
  ## The market now, for a look at it.
  result = computer.followMarket
  result.open

proc callOriginal(live: LiveMarket; market: var Market; random: var Random; listing: Address;
                  registers: openArray[(Register, int)]) =
  ## Let the original do something in the middle of the port's rules.
  live.store(market, random)
  live.computer.call(listing, registers)
  live.open
  random = live.computer.memory.readRandom

func outside*(live: LiveMarket): Outside =
  ## What the original still does: let people answer bids, or tell them about the answers.
  template doOutside(listing: Address; registers: untyped) =
    {.cast(noSideEffect).}: # the rules see only that the market has changed
      live.callOriginal(market, random, listing, registers)
  result.release = live.books.releaser
  result.decide = proc (market {.inject.}: var Market; place: BidPlace;
                        random {.inject.}: var Random) =
    doOutside((if market.isForPerson(place): askHumanAt else: answerBidAt),
              {eax: place.deal, edx: place.bid, ebx: ord(newBid)})

template ask*(live: LiveMarket; question: untyped): untyped =
  ## The answer of a rule that only looks at the `market`, but may draw from `random`.
  block:
    live.open
    template market: untyped {.inject, used.} = live.market
    var random {.inject, used.} = live.computer.memory.readRandom
    let answer = question
    live.computer.memory.writeRandom(random)
    answer

proc storeWishes*(live: LiveMarket; player: PlayerId) =
  ## Keep what a player has got to know of clubs that want him.
  live.followed.storeWishes(live.market.game, player)

proc askSeller*(live: LiveMarket; enquiry: Enquiry): Option[Refusal] =
  ## Why a club does not let another one have a player. The question can make him unhappy.
  result = live.ask: market.findRefusal(enquiry, random)
  live.storeWishes(enquiry.player)

proc store*(live: LiveMarket; id: PlayerId; player: Player) =
  ## Keep what was changed in a player. The same for a club below.
  live.open
  live.market.game.players[id] = player
  live.followed.storePlayer(live.market.game, id)

proc store*(live: LiveMarket; id: ClubId; club: Club) =
  live.open
  live.market.game.clubs[id] = club
  live.followed.storeClub(live.market.game, id)
  live.market.lookAgain(id)

proc change*(live: LiveMarket; rule: proc (market: var Market; random: var Random) {.gcsafe.}) =
  ## Let a rule change the market.
  var random = live.computer.memory.readRandom
  let (movedBefore, changedBefore) = (live.movedPlayers, live.changedClubs)
  live.open
  live.market.rule(random)
  live.store(live.market, random)
  # If another rule is in the middle of its work, it still has to store its own.
  live.movedPlayers = movedBefore
  live.changedClubs = changedBefore
