## Let a club that the computer leads answer a bid, and tell the people whom it concerns.

import std/options
import ../../ui/[bars, bids, display, languages, notices, page]
import deal_day, trade

func describeFreedom(day: DealDay; bid: Bid): string =
  ## Why a refusal does not mean much, if so. This follows on what is said of it.
  let name = day.player.secondName
  if not bid.isForced: ""
  elif day.player.isContractOver:
    " " & tr("However if {player} decides to leave, the tribunal will set the fee.", player = name)
  else:
    " " & tr("However {player} has a clause in his contract which allows him to join a bigger " &
             "club.", player = name) & " " &
      tr"If he decides to leave, the tribunal will set the fee."

func describeOwn(day: DealDay; bid: Bid): string =
  ## What becomes of a bid, for the person who has made it.
  let offer = day.game.describeBid(day.deal.player, bid)
  if bid.kind == withoutFee: return tr("Your {offer} has been received.", offer = offer)
  let answer = if bid.isForced: refused else: bid.answer.get
  case answer
  of considered: tr("Your {offer} is being considered.", offer = offer)
  of accepted: tr("Your {offer} has been accepted.", offer = offer)
  of refused: tr("Your {offer} has been refused.", offer = offer) & day.describeFreedom(bid)

func describeWaiting(club, offer: string; kind: TransferKind; moment: BidMoment): string =
  ## A bid that is not decided about yet.
  if moment != newBid: tr("{club} have made a new {offer}.", club = club, offer = offer)
  elif kind == onLoan: tr("{club} have made an {offer}.", club = club, offer = offer)
  else: tr("{club} have made a {offer}.", club = club, offer = offer)

func describeAccepted(club, offer: string; kind: TransferKind; moment: BidMoment): string =
  case moment
  of newBid:
    if kind == onLoan: tr("{club} have had an {offer} accepted.", club = club, offer = offer)
    else: tr("{club} have had a {offer} accepted.", club = club, offer = offer)
  of changedBid: tr("{club} have had a new {offer} accepted.", club = club, offer = offer)
  of lastChance: tr("{club}'s {offer} has been accepted.", club = club, offer = offer)

func describeRefused(club, offer: string; kind: TransferKind; moment: BidMoment): string =
  case moment
  of newBid:
    if kind == onLoan: tr("{club} have had an {offer} refused.", club = club, offer = offer)
    else: tr("{club} have had a {offer} refused.", club = club, offer = offer)
  of changedBid: tr("{club} have had a new {offer} refused.", club = club, offer = offer)
  of lastChance: tr("{club}'s {offer} has been refused.", club = club, offer = offer)

func describeOther(day: DealDay; bid: Bid; moment: BidMoment): string =
  ## The same for a person who only hears of it.
  let (club, offer) = (day.clubName(bid.club), day.game.describeBid(day.deal.player, bid))
  if bid.kind == withoutFee: return tr("{club} have made an {offer}.", club = club, offer = offer)
  if bid.answer == some(considered): return describeWaiting(club, offer, bid.kind, moment)
  let isRefused = bid.isForced or bid.answer == some(refused)
  let news = if isRefused: describeRefused(club, offer, bid.kind, moment)
             else: describeAccepted(club, offer, bid.kind, moment)
  news & day.describeFreedom(bid)

proc tellOthers(day: var DealDay; title, text: string) =
  ## Tell the person who is interested in the player. On the player's own page they can lose their
  ## interest and find it again; what they had begun to read they still see to its end.
  var message = Message(title: title, text: text)
  const factfileTarget = 0
  var buttons = newPage(day.display.lettering)
  buttons.addFactfile(factfileTarget, day.deal.player)
  var isRead = false
  while not isRead:
    let listener = day.listener
    message.heading = if listener.isSome: "" else: gameName
    if listener.isSome: message.team = listener.get
    isRead = day.display.askAbout(message, buttons) != factfileTarget
    day.readAll

proc tellAnswer(day: var DealDay; bid: Bid; moment: BidMoment) =
  let title = tr("Approach For {player}", player = day.player.secondName)
  if day.isHuman(bid.club): day.tell(bid.club, title, day.describeOwn(bid))
  elif day.listener.isSome: day.tellOthers(title, day.describeOther(bid, moment))

proc letClubAnswer*(display: Display; trade: Trade; place: BidPlace;
                    moment: BidMoment) =
  ## The days do not go by on their own any longer if somebody has to act now.
  trade.answerBid(place, moment)
  var day = DealDay(display: display, trade: trade, number: place.deal,
                    deal: trade.deals[place.deal])
  let bid = day.deal.bids[place.bid]
  day.tellAnswer(bid, moment)
  if bid.answer != some(refused) and day.game.isWantedByHuman(day.deal): trade.stopGoingOn
