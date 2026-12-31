## What a computer's club does for a better squad: whom it wants to buy, and whom to be rid of.

import std/sequtils
import ../[bugs, games, lists, random, teams]
import ../players/skills
import ../teams/[availability, formations, squads, suitability]
import joining, market, scouts, shortlists, wages, worth

# --- Offers ---
# Which of its players a computer's club wants to be rid of, and in what way.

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
  regular = 10 ## who has played as much with his team stays
  disappointment = -5 ## of a player who is put up for sale
  cashWanted = [1e6, 5e5, 3e5, 2e5] ## that a club wants to have, from the highest division down

func loseOne(stock: var Stock; player: Player) =
  dec stock.players
  if player.canKeepGoal: dec stock.keepers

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
  else: not player.canKeepGoal or stock.keepers > fewestKeepers

func needsPractice(market: Market; stock: Stock; player: Player): bool =
  ## Is it better to lend him out? So it is with the young who are not yet good enough, but may
  ## become so, and with goalkeepers who never play.
  const (grownUp, patience) = (23, 30)
  let business = market[stock.club]
  let shortfall = business.fairStanding - player.potential +
                  market.misjudge(player, some(stock.club))
  market.age(player) < grownUp and shortfall < patience + player.schedule mod patience -
      market.club(stock.club).personality mod patience or
    player.canKeepGoal and stock.keepers > fewestKeepers and player.settled < 0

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
  if market.estimateWorth(id, untroubled, none(ClubId), random) < leastWorth:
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

# --- Reinforcements ---
# Which players a computer's club looks for, to play better or because it has nobody for a place.

type
  Need = object
    ## What a player has to be able to do, weighed.
    lines: array[Line, int]
    sides: array[Side, int]
  Candidate = object
    id: PlayerId
    level: int ## how good the club thinks he is, less what else speaks against him
  Search = object
    ## What a club has found so far.
    club: ClubId
    candidates: seq[Candidate] ## who can still be chosen
    found: int
    foreigners: int ## in the club, or on their way
    fromElsewhere: int ## players from another part of the world in the club

const
  mostFound = 5
  fullNeed = 20
  enoughSkill = 80 ## of the points that a need gives
  suitable = 160 ## of the points for a place
  groupSize = 11 ## the first team and the substitutes
  groupCount = 2

func judgeLevel(market: Market; club: ClubId; player: Player): int =
  ## How good the manager of a club thinks that a player is.
  player.level + market.misjudge(player, some(club))

func needFor(place: Place): Need =
  ## What a place in the formation asks for.
  result.lines[lineOf(place)] = fullNeed
  let side = if place == goalPlace: center
             else:
               case range[0 .. lineWidth - 1]((place - 1) mod lineWidth)
               of 0: leftSide
               of 1 .. 3: center
               of 4: rightSide
  result.sides[side] = fullNeed

func needLike(player: Player): Need =
  ## What somebody can do who would play where this one played lately.
  const sides: array[Column, Side] = [leftSide, center, rightSide]
  result = Need()
  for past in player.lastPlaces:
    inc result.lines[past.line]
    inc result.sides[sides[past.column]]

func rateSkill(player: Player; need: Need): int =
  ## How well a player does what is needed.
  if player.canKeepGoal:
    return 2 * need.lines[0] * player.positions[goalkeeper]
  result = 0
  for position in sweeper .. attacker:
    result += need.lines[ord(position)] * player.positions[position]
  for side, weight in need.sides: result += weight * player.sides[side]

func isSeldomSeen(market: Market; club: ClubId; id: PlayerId): bool =
  ## Is he one of the unknown players of another part of the world whom the club never hears of?
  const (famous, seenOfPlayed, seenOfOthers) = (120, 4, 12)
  template player: untyped = market.game.players[id]
  if not market.game.isFromElsewhere(club, player) or player.reputation >= famous: return false
  (int(id) + int(club)) mod (if market[club].isPlayed: seenOfPlayed else: seenOfOthers) != 0

func planSpending(market: Market; club: ClubId): float =
  ## The most that a club would pay for one player. It has several places to fill.
  const (wantedSize, quarter, always) = (16, 0.25, 50_000.0)
  let business = market[club]
  let size = if business.isPlayed: market.club(club).squadSize else: wantedSize
  let buys = max(1, (wantedSize - size) div 2)
  min(max(business.funds / float(buys), always), business.funds * 3 * quarter)

func isOutOfReach(market: var Market; club: ClubId; id: PlayerId; budget: float;
                  random: var Random): bool =
  ## Can the club not have a player, whatever it does?
  const (mostSuitors, wagePart, partOfReleased) = (6, 76, 51)
  template player: untyped = market.game.players[id]
  let owner = player.club.get
  if market.isSeldomSeen(club, id) or owner == club or
      market.club(owner).reserves == some(club) or
      market.game.countSuitors(id, market.kept) > mostSuitors:
    return true
  let isLoan = market.asksForLoan(player, club)
  if not isLoan and player.transferStatus != released:
    if market.estimateWorth(id, player.whatToPay, some(club), random) > budget: return true
  if market.findRefusal(Enquiry(player: id, buyer: club, isLoan: isLoan), random).isSome:
    return true
  let part = if player.transferStatus == released: partOfReleased else: wagePart
  if market.limitWage(id, club, random) < market.demandWage(id, club) * float(part) * percent:
    return true
  market.findReluctance(Invitation(player: id, buyer: club, isLoan: isLoan)).isSome

func listCandidates(market: var Market; club: ClubId; random: var Random): seq[Candidate] =
  ## The players whom a club can have, not rated yet. All others get a mark.
  let budget = market.planSpending(club)
  result = @[]
  for id in market.game.players.ids:
    let isOut = market.isOutOfReach(club, id, budget, random)
    market.game.players[id].isMarked = isOut
    if not isOut: result.add Candidate(id: id)

func countDrawbacks(market: Market; search: Search; player: Player): int =
  ## What speaks against a player besides his level: that he may not feel at home, and that he keeps
  ## goal, as clubs have goalkeepers enough.
  const (strange, fewFromElsewhere) = (30, 3)
  let country = market[search.club].country
  result = 30 * player.positions[goalkeeper]
  if market.game.isBritish(player.nation) and not market.game.isBritish(country):
    result += 40 - player.skill(adaptability, market.age(player)) - player.attributes[influence]
  if search.fromElsewhere > fewFromElsewhere and market.game.isFromElsewhere(search.club, player):
    result += 5 * (search.fromElsewhere - fewFromElsewhere)
  if player.nation != country and not market.club(player.nation.get).isInEuropeanUnion:
    result += strange

func startSearch(market: var Market; club: ClubId; random: var Random): Search =
  const (smallSquad, playersPerForeigner) = (20, 5)
  result = Search(club: club, candidates: market.listCandidates(club, random))
  template team: untyped = market.game.clubs[club]
  for i in 0 ..< team.squadSize:
    template player: untyped = market.game.players[team.squad[i].get]
    if market.game.isFromElsewhere(club, player): inc result.fromElsewhere
    if market.game.isForeigner(player, club): inc result.foreigners
  if not market[club].isPlayed and team.squadSize < smallSquad:
    result.foreigners += (smallSquad - team.squadSize) div playersPerForeigner
  for candidate in result.candidates.mitems:
    template player: untyped = market.game.players[candidate.id]
    candidate.level = market.judgeLevel(club, player) - market.countDrawbacks(result, player)

func rateCost(market: Market; club: ClubId; player: Player; price: float; gain: int): int =
  ## What the price of a player takes from what he is worth to a club: more if it is poor, and if he
  ## is hardly better than whom it has. With `temptingPrices` a club with very much money likes a
  ## player the more, the more he costs.
  const (rich, unit, lastMonths, leastPrice) = (1e7, 2e6, 4, 1.0)
  let funds = market[club].funds
  var price = max(price, leastPrice)
  if market.hasFreeTransfers(market[player.club.get].country) and
      market.today.monthsUntil(player.contractEnds.get(longAgo)) < lastMonths:
    price = 0
  result = 0
  if funds - price < rich:
    result = int((11 - funds / unit) * price /
                 float(max(1, gain) * 100_000))
    if temptingPrices notin market.kept: result = max(0, result)
  if player.club == market.game.freeTransfer:
    let fame = case player.callUp
      of notCalledUp: 0
      of inNationalTeam, sentHomeInjured: 4
      of inUnder21Team: 1
    let games = max(fame, player.nationalSeason.games)
    result += min(30, market[player.nation.get].standing * games div 25)

func findBest(market: Market; search: Search; need: Need; least: int; random: var Random):
             Option[PlayerId] =
  ## The best buy for a need, who has to be better than `least`, but not far too good for the club.
  const mostForeigners = 4
  let club = search.club
  let mostAbove = 50 - market[club].standing div 10
  var best = 0
  result = none(PlayerId)
  for candidate in search.candidates:
    let (id, level) = (candidate.id, candidate.level)
    template player: untyped = market.game.players[id]
    if least != 0 and (level <= least or market[club].fairStanding - level > mostAbove) or
        search.foreigners >= mostForeigners and market.game.isForeigner(player, club) or
        player.rateSkill(need) < enoughSkill:
      continue
    let price = market.estimateWorth(id, asked, some(club), random)
    let value = level - market.rateCost(club, player, price, level - least)
    if result.isNone or value > best:
      result = some(id)
      best = value

func add(market: var Market; search: var Search; id: PlayerId; insteadOf: Option[PlayerId];
         importance: int; random: var Random) =
  ## Put a player on the list of the club.
  let club = search.club
  market.game.putOnShortlist(club, search.found, ShortlistPlace(
    player: some(id), insteadOf: insteadOf, importance: importance), random)
  market.game.players[id].isMarked = true
  search.candidates.keepItIf(it.id != id)
  inc search.found
  if market.game.isForeigner(market.player(id), club): inc search.foreigners

func fillFormation(market: var Market; search: var Search; squad: seq[PlayerId];
                   random: var Random) =
  ## Look for somebody for each place of the formation that nobody in the squad can take.
  template club: untyped = market.game.clubs[search.club]
  let number = if club.manager.isSome: market.game.managers[club.manager.get].formation
               else: club.formation
  let least = if market[search.club].isPlayed: 0 else: market[search.club].fairStanding div 2 + 60
  var isTaken = newSeq[bool](squad.len)
  for place in allFormations[number].places:
    if search.found >= mostFound: return
    var isFilled = false
    for i, id in squad:
      if not isTaken[i] and market.player(id).rateSkill(Place(place)) >= suitable:
        isTaken[i] = true
        isFilled = true
        break
    if isFilled: continue
    let best = market.findBest(search, needFor(place), least, random)
    if best.isSome: market.add(search, best.get, none(PlayerId), 1, random)

func improveSquad(market: var Market; search: var Search; squad: seq[PlayerId];
                  random: var Random) =
  ## Look for somebody better than each of the first team, from the worst on, and then than each of
  ## the substitutes.
  for group in 1 .. groupCount:
    for i in countdown(group * groupSize - 1, (group - 1) * groupSize):
      if search.found >= mostFound: return
      if i >= squad.len: continue
      template player: untyped = market.game.players[squad[i]]
      let best = market.findBest(search, player.needLike, player.level, random)
      if best.isSome: market.add(search, best.get, some(squad[i]), group, random)

func findTalent(market: Market; search: Search): Option[PlayerId] =
  ## The most promising young player whom a scout recommends.
  const grownUp = 25
  var best = 0
  result = none(PlayerId)
  for candidate in search.candidates:
    let id = candidate.id
    template player: untyped = market.game.players[id]
    if market.asksForLoan(player, search.club) or market.age(player) >= grownUp: continue
    let promise = market.judgeLevel(search.club, player) + player.potential
    if result.isSome and promise <= best: continue
    for scout in 0 ..< scoutCount:
      if market.askScout(search.club, scout, id).isSome:
        result = some(id)
        best = promise
        break

func findReinforcements*(market: var Market; club: ClubId; squad: seq[PlayerId];
                         random: var Random) =
  ## Make the list of players whom a club wants. Its squad has to be in the order in which the club
  ## would choose them. Afterwards everybody is marked whom it did not look at or has chosen.
  market.game.clearShortlist(club)
  var search = market.startSearch(club, random)
  market.fillFormation(search, squad, random)
  market.improveSquad(search, squad, random)
  while market[club].isPlayed and search.found < mostFound:
    let talent = market.findTalent(search)
    if talent.isNone: return
    market.add(search, talent.get, none(PlayerId), 2, random)

# --- Plans ---

type Plan* = enum
  ## What a club thinks about.
  everything, whomToSell, whomToBuy

func rankSquad(market: Market; club: ClubId): seq[PlayerId] =
  ## The players of a club: first the eleven who have played most and then the next eleven, the best
  ## first in each group, and then the rest.
  result = toSeq(market.club(club).squadPlayers)
  result.sortByWorth(result.mapIt(market.player(it).settled))
  for group in 0 ..< groupCount:
    let start = group * groupSize
    if start > result.high: return
    let last = min(start + groupSize, result.len) - 1
    let levels = result[start .. last].mapIt(market.judgeLevel(club, market.player(it)))
    result.toOpenArray(start, last).sortByWorth(levels)

func planSquad*(market: var Market; club: ClubId; plan: Plan; release: ReleasePlayer;
                random: var Random) =
  ## Let a club think about its players, and about those of others.
  let squad = market.rankSquad(club)
  if plan != whomToBuy: market.offerPlayers(club, squad, release, random)
  if plan == whomToSell: return
  # If it has just released somebody, the original forgets the last ones and not him.
  let left = if miscountedSquads in market.kept: squad[0 ..< market.club(club).squadSize]
             else: squad.filterIt(market.player(it).club == some(club))
  market.findReinforcements(club, left, random)

# --- All squads ---
# All clubs plan their squads one after the other, for example near the end of a season.

func canPlan(market: Market; club: ClubId): bool =
  ## Clubs that the computer leads and that can buy players.
  const attractive = 100 ## enough for a club whose league is not played
  let business {.cursor.} = market[club]
  business.isReal and not business.isLedByHuman and not market.game.isNational(club) and
    (business.isPlayed or business.funds > 0 and business.pull >= attractive)

func nextToPlan(market: Market; hasPlanned: seq[bool]): Option[ClubId] =
  ## The club with the most pull among those that have not planned yet.
  result = none(ClubId)
  for club in market.game.clubs.ids:
    if not hasPlanned[int(club)] and market.canPlan(club) and
        (result.isNone or market[club].pull > market[result.get].pull):
      result = some(club)

func planAllSquads*(market: var Market; release: ReleasePlayer; random: var Random;
                    look: proc (club: ClubId) {.gcsafe.} = nil): seq[bool]
                   {.discardable, effectsOf: look.} =
  ## Let the clubs think about whom to sell, and then about whom to buy. The most attractive ones
  ## come first, and what they plan can change the others. `look` hears of each that will buy.
  ## Returns which clubs have planned.
  result = @[]
  for plan in whomToSell .. whomToBuy:
    result = newSeq[bool](market.game.clubs.len)
    while (let club = market.nextToPlan(result); club.isSome):
      if plan == whomToBuy and look != nil: look(club.get)
      market.planSquad(club.get, plan, release, random)
      result[int(club.get)] = true
