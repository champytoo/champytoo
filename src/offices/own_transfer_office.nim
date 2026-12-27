## The talks about players of a world.

import ../mode/[bid_answers, bid_decision, deal_days, market_office, other_player, own_player]
import ../sim/[bids, shopping]
import doors, own_people

type OwnTransferOffice = ref object of MarketOffice
  people: OwnPeople

template world(office: OwnTransferOffice): World = office.people.world

proc newTransferOffice*(people: OwnPeople): TransferOffice =
  let mistakes = people.mistakes
  OwnTransferOffice(people: people, books: people.books,
                    keepsCancelledOffers: keptCancelledOffers in mistakes,
                    cutsBosmanNews: cutBosmanNews in mistakes,
                    namesWrongClub: wrongExchangeClub in mistakes)

method consult(office: OwnTransferOffice; rule: MarketRule) =
  let people = office.people
  people.onMarket: people.market.rule(people.random)

method apply(office: OwnTransferOffice; rule: MarketRule) =
  office.consult(rule)
  office.people.showNews

method storeUnhappiness(office: OwnTransferOffice; player: PlayerId) = discard
  ## It is where it belongs.

method look(office: OwnTransferOffice) =
  let people = office.people
  people.onMarket: people.market.lookAgain

method game(office: OwnTransferOffice): lent Game = office.people.world.game

method readGame(office: OwnTransferOffice): Game =
  office.look
  office.world.game

method storePlayer(office: OwnTransferOffice; id: PlayerId; player: Player) =
  office.world.game.players[id] = player

method storeClub(office: OwnTransferOffice; id: ClubId; club: Club) =
  ## Whoever changes what others think of a club, such as its money, also calls `look` afterwards.
  office.world.game.clubs[id] = club

method readDeals(office: OwnTransferOffice): seq[Deal] = office.world.deals

method readDeal(office: OwnTransferOffice; number: int): Deal = office.world.deals[number]

method countDeals(office: OwnTransferOffice): int = office.world.deals.len

method storeDeal(office: OwnTransferOffice; number: int; deal: Deal) =
  template deals: untyped = office.world.deals
  if number == deals.len: deals.add deal else: deals[number] = deal

method dropFinishedBids(office: OwnTransferOffice; deal: int): bool =
  office.world.deals.dropFinishedBids(deal)

method readRandom(office: OwnTransferOffice): Random = office.world.random

method storeRandom(office: OwnTransferOffice; random: Random) = office.world.random = random

method stopGoingOn(office: OwnTransferOffice) = office.world.plan.waitsForPlayer = true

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

proc connect*(doors: Doors; people: OwnPeople) =
  ## Let the doors lead to what persons can do about players.
  let (office, display) = (people.newTransferOffice, people.display)
  let doors {.cursor.} = doors # they have what is behind them, and not the other way round
  doors.decideAboutOwn = proc (player: PlayerId) =
    doors.whileDealing: display.decideAboutPlayer(office, player)
  doors.decideAboutOther = proc (player: PlayerId; team: ClubId) =
    doors.whileDealing: display.decideAboutOther(office, player, team)
