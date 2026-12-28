## Which of its players a computer's club wants to be rid of, and in what way.

import ../random
import foreigners, market, worth

type
  ReleasePlayer* = proc (market: var Market; id: PlayerId;
                         random: var Random) {.noSideEffect, gcsafe.}
    ## Lets a player go without a new club, with all that comes with it.
  Stock = object
    ## What a club has left if everybody goes who is offered.
    club: ClubId
    players, keepers, homePlayers: int
    income: float ## that they are to bring

const
  fewestKeepers = 2
  regular = 10 ## who has played as much with his team stays
  disappointment = -5 ## of a player who is put up for sale
  cashWanted = [1e6, 5e5, 3e5, 2e5] ## that a club wants to have, from the highest division down

func isAnyKeeper(player: Player): bool = player.positions[goalkeeper] > 0

func loseOne(stock: var Stock; player: Player) =
  dec stock.players
  if player.isAnyKeeper: dec stock.keepers

func price(market: var Market; id: PlayerId; random: var Random) =
  ## Ask for a player what he is worth.
  market.game.players[id].askingPrice =
    market.estimateWorth(id, freeOnContractEnd, none(ClubId), random)

func offer(market: var Market; stock: var Stock; id: PlayerId; before: TransferStatus;
           random: var Random) =
  ## Put a player up for sale. He does not like it, unless he was already.
  template player: untyped = market.game.players[id]
  player.transferStatus = forSale
  market.price(id, random)
  if before notin {forSale, wantsToGo}: market.changeMorale(id, disappointment, random)
  stock.loseOne player
  stock.income += player.askingPrice

func takeStock(market: var Market; club: ClubId; random: var Random): Stock =
  ## Count the players. Those who are sure to leave do not count, but get a new price. With
  ## `miscountedSquads` a foreigner among them is taken from the players of the country.
  template team: untyped = market.game.clubs[club]
  result = Stock(club: club, players: team.squadSize, keepers: market.countKeepers(club))
  for i in 0 ..< team.squadSize:
    let id = team.squad[i].get
    template player: untyped = market.game.players[id]
    let isAtHome = not market.game.isForeigner(player, club)
    if isAtHome: inc result.homePlayers
    if player.transferStatus == wantsToGo and player.isContractOver:
      market.price(id, random)
      result.loseOne player
      result.income += player.askingPrice
      let isWrongOne = miscountedSquads in market.kept
      if isAtHome != isWrongOne: dec result.homePlayers

func canSpare(market: Market; stock: Stock; player: Player): bool =
  ## Would the club have enough without him?
  template club: untyped = market.game.clubs[stock.club]
  if market.isPlayerManager(player, stock.club): false
  elif market[stock.club].isPlayed and
      stock.players <= market.game.competitions[club.division.get].leastSquad: false
  else: not player.isAnyKeeper or stock.keepers > fewestKeepers

func needsPractice(market: Market; stock: Stock; player: Player): bool =
  ## Is it better to lend him out? So it is with the young who are not yet good enough, but may
  ## become so, and with goalkeepers who never play.
  const (grownUp, patience) = (23, 30)
  let business = market[stock.club]
  let shortfall = business.fairStanding - player.potential +
                  market.misjudge(player, some(stock.club))
  market.age(player) < grownUp and shortfall < patience + player.schedule mod patience -
      market.club(stock.club).personality mod patience or
    player.isAnyKeeper and stock.keepers > fewestKeepers and player.settled < 0

func decide(market: var Market; stock: var Stock; id: PlayerId; release: ReleasePlayer;
            random: var Random) =
  ## Think again about a player who is not sure to leave.
  const (homePlayersNeeded, youngest, leastWorth) = (17, 18, 25_000.0)
  template player: untyped = market.game.players[id]
  let before = player.transferStatus
  player.transferStatus = undecided
  if not player.hasWorkPermit:
    stock.loseOne player
    market.release(id, random)
    return
  if not market.canSpare(stock, player) or player.settled >= regular: return
  if market.needsPractice(stock, player):
    if player.daysInjured == 0 and not player.isOnLoan:
      player.transferStatus = forLoan
      stock.loseOne player
    return
  if market[stock.club].tier == 0 and stock.homePlayers <= homePlayersNeeded or
      market.age(player) <= youngest:
    return
  if not market.game.isForeigner(player, stock.club): dec stock.homePlayers
  if market.estimateWorth(id, untroubled, none(ClubId), random) <
      leastWorth:
    if miscountedSquads notin market.kept: stock.loseOne player
    market.release(id, random)
  else: market.offer(stock, id, before, random)

func raiseMoney(market: var Market; stock: var Stock; random: var Random) =
  ## While a club needs money, let it sell the player who brings most nearly as much.
  let club = stock.club
  if not market[club].isPlayed or market.club(club).isReserveTeam: return
  let wanted = cashWanted[market[club].tier]
  while true:
    let need = wanted - market[club].funds - stock.income
    if need <= 0: return
    var best: tuple[id: Option[PlayerId]; gap: float]
    for i in 0 ..< market.club(club).squadSize:
      let id = market.club(club).squad[i].get
      if market.player(id).transferStatus != undecided: continue
      let gap = abs(market.estimateWorth(id, freeOnContractEnd, none(ClubId), random) - need)
      if best.id.isNone or gap < best.gap: best = (some(id), gap)
    if best.id.isNone: return
    market.offer(stock, best.id.get, undecided, random)

func offerPlayers*(market: var Market; club: ClubId; squad: seq[PlayerId];
                   release: ReleasePlayer; random: var Random) =
  ## Decide about each player of a club, from the last of its squad in the order in which the club
  ## would choose them.
  var stock = market.takeStock(club, random)
  for i in countdown(squad.high, 0):
    template player: untyped = market.game.players[squad[i]]
    let isSettled = case player.transferStatus
      of undecided, forSale, forLoan: false
      of wantsToGo: player.isContractOver
      of released, keptByClub: true
    if not isSettled: market.decide(stock, squad[i], release, random)
  market.raiseMoney(stock, random)
