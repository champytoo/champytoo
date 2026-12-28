## What players complain about.

import ../[bugs, random, teams]
import ../transfers/[market, wages, worth]

type
  Complaint* = enum
    wantsOtherClub, wantsBiggerClub, wantsToPlay, wantsContract, dislikesPrice
  Thought = object
    complaint: Option[Complaint]
    isQuiet: bool ## he does not say so

const
  restlessDays = 28 ## without a contract
  mostSettled = 90 ## who plays as much cannot say that he is left out

func isNewHere(market: Market; player: Player): bool =
  ## Is it too early for him to complain? The famous are less patient.
  not player.isContractOver and
    player.joined.get(Date(year: 1900)).monthsUntil(market.today) < 18 - player.reputation div 25

func countPatience(market: Market; id: PlayerId): int =
  ## How much better than his club he can be before he minds.
  template player: untyped = market.game.players[id]
  let interest = case player.suitors
    of 0: 20
    of 1: -10
    else: -20
  market.game.liking(id, player.club.get) + 25 - player.level div 5 + interest

func wantsToLeave(market: Market; player: Player; patience: int): Option[Complaint] =
  ## Is he too good for his club?
  const (fine, old, asked) = (150, 30, 10)
  let club = player.club.get
  let restlessness = if player.transferStatus == wantsToGo: asked else: 0
  if market[club].pull > fine or market.age(player) > old: return none(Complaint)
  let comfort = (player.settled - restlessness) div 8
  let excess = player.level + restlessness - (market[club].fairPull + patience + comfort)
  if excess <= 0: none(Complaint)
  elif excess + patience + comfort < 0: some(wantsOtherClub)
  else: some(wantsBiggerClub)

func isLeftOut(market: Market; player: Player; patience: int): bool =
  ## Does he play too little for his reputation? The more patience he has, the less he minds. With
  ## `reversedPatience` it is the other way round.
  const (firstSeason, october) = (1997, 10)
  let today = market.today
  if today.year == firstSeason and today.month < october or
      market.age(player) <= player.aging mod 5 + 18:
    return false
  let club = player.club.get
  let restlessness = if player.transferStatus == wantsToGo: 10 else: 0
  let homesick = if market.game.isFromElsewhere(club, player): player.reputation div 5 else: 0
  # The higher number lets about as many complain as in the original.
  let (impatience, usual) = if reversedPatience in market.kept: (patience, 40)
                            else: (-patience, 88)
  let expected = 4 * (player.reputation - market[club].fairPull + impatience) div 5 + usual -
                 player.attributes[determination] div 2 + homesick
  let settled = player.settled - restlessness
  settled < expected and settled < mostSettled

func lacksContract(market: Market; id: PlayerId): bool =
  ## Has he waited too long for a contract that he would sign?
  template player: untyped = market.game.players[id]
  player.isContractOver and player.daysOutOfContract >= restlessDays and
    (player.offer.isNone or not market.acceptsContract(id, player.club.get, player.offer.get,
                                                       player.findOutlook))

func findsPriceTooHigh(market: Market; id: PlayerId; random: var Random): bool =
  ## Does his club want so much for him that nobody will buy him?
  const (leastExcess, pounds) = (200_000.0, 10.0)
  template player: untyped = market.game.players[id]
  template estimate(kind: WorthOf): float = market.estimateWorth(id, kind, none(ClubId), random)
  let accepted = float(player.settled div 10 + 12)
  let price = estimate(asked) * pounds
  if price / max(1, estimate(freeOnContractEnd)) <= accepted: return false
  let wanted = estimate(asked)
  leastExcess < wanted - estimate(freeOnContractEnd)

func think(market: var Market; id: PlayerId; random: var Random): Thought =
  ## What a player thinks of his club now. One who plays regularly keeps quiet about his price, but
  ## it makes him less happy.
  const regular = 80
  template player: untyped = market.game.players[id]
  let club = player.club.get
  if player.transferStatus == released or market.isPlayerManager(player, club) or
      player.isMadeUp or market.isNewHere(player):
    return
  let patience = market.countPatience(id)
  result.complaint = market.wantsToLeave(player, patience)
  if result.complaint.isSome: return
  if market.isLeftOut(player, patience): result.complaint = some(wantsToPlay)
  elif market.lacksContract(id): result.complaint = some(wantsContract)
  elif market.findsPriceTooHigh(id, random):
    result.complaint = some(dislikesPrice)
    result.isQuiet = player.settled > regular
    if result.isQuiet: market.changeMorale(id, -random.below(11), random)

func findComplaint*(market: var Market; id: PlayerId; random: var Random): Option[Complaint] =
  ## What a player complains about now.
  let thought = market.think(id, random)
  if thought.isQuiet: none(Complaint) else: thought.complaint

func findGrief*(market: var Market; id: PlayerId; random: var Random): Option[Complaint] =
  ## What his page says that he minds, even if he keeps quiet about it.
  market.think(id, random).complaint

func isContent*(market: var Market; id: PlayerId; random: var Random): bool =
  ## Is there nothing at all that he minds?
  market.think(id, random).complaint.isNone
