## What players complain about, and what else a person is told about them.

import ../[bugs, random, teams]
import ../transfers/[market, shortlists, wages, worth]

# --- Complaints ---
# What a player minds about his club, and whether he says so.

type
  Complaint* = enum
    wantsOtherClub, wantsBiggerClub, wantsToPlay, wantsContract, dislikesPrice
  Thought* = object
    complaint*: Option[Complaint]
    isQuiet*: bool ## he does not say so

const
  restlessDays = 28 ## without a contract
  mostSettled = 90 ## who plays as much cannot say that he is left out

func isNewHere(market: Market; player: Player): bool =
  ## Is it too early for him to complain? The famous are less patient.
  not player.isContractOver and
    player.joined.get(longAgo).monthsUntil(market.today) < 18 - player.reputation div 25

func countPatience(market: Market; id: PlayerId): int =
  ## How much better than his club he can be before he minds.
  template player: untyped = market.game.players[id]
  let interest = case market.game.countSuitors(id, market.kept)
    of 0: 20
    of 1: -10
    else: -20
  market.game.liking(id, player.club.get) + 25 - player.level div 5 + interest

func restlessness(player: Player): int = (if player.transferStatus == wantsToGo: 10 else: 0)
  ## What it adds to his wish to go that he has said so already.

func wantsToLeave(market: Market; player: Player; patience: int): Option[Complaint] =
  ## Is he too good for his club?
  const (fine, old) = (150, 30)
  let club = player.club.get
  if market[club].pull > fine or market.age(player) > old: return none(Complaint)
  let comfort = (player.settled - player.restlessness) div 8
  let excess = player.level + player.restlessness - (market[club].fairPull + patience + comfort)
  if excess <= 0: none(Complaint)
  elif excess + patience + comfort < 0: some(wantsOtherClub)
  else: some(wantsBiggerClub)

func isLeftOut(market: Market; player: Player; patience: int): bool =
  ## Does he play too little for his reputation? The more patience he has, the less he minds. With
  ## `reversedPatience` it is the other way round.
  const october = 10
  let today = market.today
  if today.year == market.game.firstSeason and today.month < october or
      market.age(player) <= player.aging mod 5 + 18:
    return false
  let club = player.club.get
  let homesick = if market.game.isFromElsewhere(club, player): player.reputation div 5 else: 0
  # The higher number lets about as many complain as in the original.
  let (impatience, usual) = if reversedPatience in market.kept: (patience, 40)
                            else: (-patience, 88)
  let expected = 4 * (player.reputation - market[club].fairPull + impatience) div 5 + usual -
                 player.attributes[determination] div 2 + homesick
  let settled = player.settled - player.restlessness
  settled < expected and settled < mostSettled

func lacksContract(market: Market; id: PlayerId): bool =
  ## Has he waited too long for a contract that he would sign?
  template player: untyped = market.game.players[id]
  player.isContractOver and player.daysOutOfContract >= restlessDays and
    (player.offer.isNone or not market.acceptsContract(id, player.club.get, player.offer.get,
                                                       player.wishedTerm))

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

func bearSilently*(market: var Market; id: PlayerId; random: var Random) =
  ## It makes a player less happy to mind something and not to say so.
  market.changeMorale(id, -random.below(11), random)

func think*(market: var Market; id: PlayerId; random: var Random): Thought =
  ## What a player thinks of his club now. One who plays regularly keeps quiet about his price. That
  ## changes nothing, but with `changedByLooking` it makes him less happy each time.
  const regular = 80
  template player: untyped = market.game.players[id]
  let club = player.club.get
  result = Thought()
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
    if result.isQuiet and changedByLooking in market.kept: market.bearSilently(id, random)

func findComplaint*(market: var Market; id: PlayerId; random: var Random): Option[Complaint] =
  ## What a player complains about now.
  let thought = market.think(id, random)
  if thought.isQuiet: none(Complaint) else: thought.complaint

func findGrief*(market: var Market; id: PlayerId; random: var Random): Option[Complaint] =
  ## What his page says that he minds, even if he keeps quiet about it.
  market.think(id, random).complaint

# --- Reports ---
# What a person is told about players when a day goes by, and what follows from it.
#
# The day of a player goes in steps, in this order. Each brings one report at most, which the
# person reads before anything else happens.

type
  PlayerStep* = enum
    healthStep, conditionStep
    domesticBanStep, domesticBanStartStep, domesticReturnStep
    europeanBanStep, europeanBanStartStep, europeanReturnStep
    internationalBanStep, internationalBanStartStep, internationalReturnStep
    workPermitStep, contractEndStep, offerStep, answerStep, waitingStep
    toReservesStep, fromReservesStep, fameStep
    wishStep, loanStep, moodStep
  Duty* = object
    ## The next matches of a national team, when a player of it is hurt.
    matches*: string ## in the original's words, such as `for the game against Italy`
    canReplace*: bool ## there is still time to call up somebody else
  ReportKind* = enum
    injured, recovered
    suspended, suspendedLonger, suspensionBegun, suspensionOver
    permitExpired, permitRenewed
    contractOver, contractSigned, contractRejected
    leavesForNothing ## as his contract says so
    leavesByRuling ## of the court that gave this right to all players
    asksToLeave ## a question: is he put on the list?
    hasToBeListed, isToldToStay, isListed, wantsToStay
    isRecalled, loanOver
  Report* = object
    kind*: ReportKind
    player*: PlayerId
    team*: ClubId ## whose manager is told
    isForCountry*: bool ## his country hears what is written for his club
    ban*: BanKind ## if it is about one
    duty*: Option[Duty] ## what an injury means for his country
    isWithdrawn*: bool ## and that it did not wait for its manager
    clause*: Option[ReleaseClause] ## that has ended his contract
    complaint*: Complaint ## why he asks to leave
  Aftermath* = enum
    ## What happens when the report has been read.
    nothingFollows
    isReleased ## he is without a club
    joinsReserves ## of his club, who lends him to nobody
    returnsFromLoan
    accepts, refuses ## to stay at his club, or to put him on the list
  Outcome* = object
    ## What a step of the day leads to.
    report*: Option[Report]
    aftermath*: Aftermath

func banKind*(step: range[domesticBanStep .. internationalReturnStep]): BanKind =
  ## Which ban a step is about.
  case step
  of domesticBanStep .. domesticReturnStep: domesticBan
  of europeanBanStep .. europeanReturnStep: europeanBan
  of internationalBanStep .. internationalReturnStep: internationalBan

func reports*(kind: ReportKind; player: PlayerId; team: ClubId): Outcome =
  ## An outcome that is only something to tell.
  Outcome(report: some(Report(kind: kind, player: player, team: team)))

func clubToTell*(market: Market; player: Player): Option[ClubId] =
  ## The club of a person that has to know about a player: his own, or that where he is on loan.
  if market[player.club.get].isLedByHuman: player.club
  elif player.isOnLoan and market[player.loanClub.get].isLedByHuman: player.loanClub
  else: none(ClubId)
