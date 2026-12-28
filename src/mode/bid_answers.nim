## Let a club that the computer leads answer a bid, and tell the people whom it concerns.

import std/[options, strutils]
import ../ui/[bars, bids, display, notices, page]
import deal_day, transfer_office

func describeFreedom(day: DealDay; bid: Bid): string =
  ## Why a refusal does not mean much, if so.
  let name = day.player.secondName
  if not bid.isForced: ""
  elif day.player.isContractOver:
    " However if " & name & " decides to leave, the tribunal will set the fee."
  else:
    " However " & name & " has a clause in his contract which allows him to join a bigger club. " &
      "If he decides to leave, the tribunal will set the fee."

func describeOwn(day: DealDay; bid: Bid): string =
  ## What becomes of a bid, for the person who has made it.
  let offer = "Your " & day.game.describeBid(day.deal.player, bid)
  if bid.kind == withoutFee: return offer & " has been received."
  if bid.isForced: return offer & " has been refused." & day.describeFreedom(bid)
  case bid.answer.get
  of considered: offer & " is being considered."
  of accepted: offer & " has been accepted."
  of refused: offer & " has been refused."

func describeOther(day: DealDay; bid: Bid; moment: BidMoment): string =
  ## The same for a person who only hears of it.
  let (club, offer) = (day.clubName(bid.club), day.game.describeBid(day.deal.player, bid))
  if bid.kind == withoutFee: return club & " have made an " & offer & "."
  let news = if moment == newBid: "" else: "new "
  if bid.answer == some(considered):
    return club & " have made a " & news & offer & "."
  let start = case moment
    of newBid, changedBid: club & " have had a " & news & offer
    of lastChance: club & "'s " & offer & " has been"
  let answer = if bid.isForced or bid.answer == some(refused): " refused." else: " accepted."
  start & answer & day.describeFreedom(bid)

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
  let title = "Approach For " & day.player.secondName
  if day.isHuman(bid.club): day.tell(bid.club, title, day.describeOwn(bid))
  elif day.listener.isSome:
    day.tellOthers(title,
                   day.describeOther(bid, moment).replace(" a approach ", " an approach "))

proc letClubAnswer*(display: Display; office: TransferOffice; place: BidPlace;
                    moment: BidMoment) =
  ## The days do not go by on their own any longer if somebody has to act now.
  office.answerBid(place, moment)
  var day = DealDay(display: display, office: office, number: place.deal,
                    deal: office.readDeal(place.deal))
  let bid = day.deal.bids[place.bid]
  day.tellAnswer(bid, moment)
  if bid.answer != some(refused) and day.game.isWantedByHuman(day.deal): office.stopGoingOn
