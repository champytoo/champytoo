## The talks about players of a world, and the clubs that look for some.

import ../sim/[bids, shopping]
import bid_answers, bid_decision, deal_days, own_people, transfer_office

proc letTalksGoOn*(people: OwnPeople) =
  ## Let everybody who takes part in a deal go on with it for a day.
  people.display.passDayOfDeals(people.newTransferOffice)

proc decide(people: OwnPeople; office: TransferOffice; place: BidPlace; isForPerson: bool) =
  ## Let whoever has the player answer a bid that was just made.
  if isForPerson: people.display.decideAboutBid(office, place, newBid)
  else: people.display.letClubAnswer(office, place, newBid)

proc letClubsShop*(people: OwnPeople) =
  ## Let the computer's clubs look for players.
  let office = people.newTransferOffice
  let outside = Outside(
    release: people.books.releaser,
    decide: proc (market: var Market; place: BidPlace; random: var Random) =
      let isForPerson = market.isForPerson(place)
      {.cast(noSideEffect).}: # the rules see only that the market has changed
        people.whileOthersAct: people.decide(office, place, isForPerson))
  people.onNewMarket: people.market.shopAround(outside, people.random)
  people.showNews
