## The talks about players of a world, and the clubs that look for some.

import ../../sim/transfers/[bids, shopping]
import ../days/everybody
import bid_answers, bid_decision, deal_days, trade

proc letTalksGoOn*(people: People) =
  ## Let everybody who takes part in a deal go on with it for a day.
  people.display.passDayOfDeals(people.newTrade)

proc decide(people: People; trade: Trade; place: BidPlace; isForPerson: bool) =
  ## Let whoever has the player answer a bid that was just made.
  if isForPerson: people.display.decideAboutBid(trade, place, newBid)
  else: people.display.letClubAnswer(trade, place, newBid)

proc letClubsShop*(people: People) =
  ## Let the computer's clubs look for players.
  let trade = people.newTrade
  let outside = Outside(
    release: people.books.releaser,
    decide: proc (market: var Market; place: BidPlace; random: var Random) =
      let isForPerson = market.isForPerson(place)
      {.cast(noSideEffect).}: # the rules see only that the market has changed
        people.whileOthersAct: people.decide(trade, place, isForPerson))
  people.onNewMarket: people.market.shopAround(outside, people.random)
  people.showNews
