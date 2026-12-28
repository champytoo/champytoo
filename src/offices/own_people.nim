## Everybody in a world, while the rules of a day change them one after the other.
##
## The rules need the game in the market. Everything else, such as a page, looks for it in the
## world. So it goes to and fro, which costs nothing. What the market has worked out about each club
## stays there, as that takes longer.

import ../sim/[bugs, impression, market, moves, random]
import ../ui/display
import ../world/[bookkeeping, guest_seats, news, worlds]
export bugs, market, moves, news, random, worlds

type
  OwnPeople* = ref object
    world*: World
    market*: Market
    random*: Random ## that of the world, while the game is in the market
    display*: Display
    books*: Books
    kept*: set[Bug] ## of the original that stay
    news: News ## that nobody has read yet

proc newPeople*(world: World; display: Display; kept: set[Bug] = {}): OwnPeople =
  let news = News()
  OwnPeople(world: world, display: display, news: news, kept: kept,
            market: openMarket(Game(), world.fixturesOn, kept),
            books: world.openBooks(marksExchanges = exchangeByTribunal in kept, news.tellMoves))

func misjudged*(people: OwnPeople): set[Misjudgement] =
  ## What stays wrong when it is judged how good a player seems.
  misjudge(forgottenPrime in people.kept, ignoredSkills in people.kept)

proc enterMarket*(people: OwnPeople) =
  ## Let the rules have the game. The templates below are safer.
  let world = people.world
  world.seatGuests(world.game)
  people.market.game = move world.game
  people.market.deals = move world.deals
  people.random = world.random

proc leaveMarket*(people: OwnPeople) =
  let world = people.world
  world.game = move people.market.game
  world.keepGuests(world.game)
  world.deals = move people.market.deals
  world.random = people.random

template onMarket*(everybody: OwnPeople; action: untyped) =
  ## Do something on the market, which knows all clubs as they are.
  everybody.enterMarket
  try: action
  finally: everybody.leaveMarket

template onNewMarket*(everybody: OwnPeople; action: untyped) =
  ## The same after anything may have changed the clubs.
  everybody.onMarket:
    everybody.market.lookAgain
    action

template offMarket*(everybody: OwnPeople; action: untyped) =
  ## Do something in the middle of that for which the game has to be in the world, such as a page.
  everybody.leaveMarket
  try: action
  finally: everybody.enterMarket

template whileOthersAct*(everybody: OwnPeople; action: untyped) =
  ## The same if it can change something.
  everybody.offMarket: action
  everybody.market.lookAgain

template ask*(everybody: OwnPeople; question: untyped): untyped =
  ## The answer of a rule that only looks at the `market`, but may draw from `random`.
  block:
    let people = everybody
    template market: untyped {.inject, used.} = people.market
    template random: untyped {.inject, used.} = people.random
    var answer: typeof(question)
    people.onMarket: answer = question
    answer

proc showNews*(people: OwnPeople) =
  ## Let everybody read what has happened on the market.
  people.news.show(people.display)
