## Everybody in a world, while the rules of a day change them one after the other.
##
## The rules need the game in the market. Everything else, such as a page, looks for it in the
## world. So it goes to and fro, which costs nothing. What the market has worked out about each club
## stays there, as that takes longer.

import ../sim/[impression, market, moves, random]
import ../ui/display
import ../world/[bookkeeping, guest_seats, news, worlds]
export market, moves, news, random, worlds

type
  YearMistake* = enum
    ## What the original does wrongly while the days go by, if it is to stay.
    forgottenPrime ## players in their best years seem to be worth less
    ignoredSkills ## stamina and other skills do not count for how good a player seems
    markedExchanges ## a player who comes in exchange looks as if a tribunal had decided it
    forgottenReopening ## nobody hears that clubs may change players again
    keptCancelledOffers ## leaving the page of a bid that is adjusted keeps the changes
    cutBosmanNews ## the news that a player goes for nothing does not say who and where
    wrongDayForUnder21 ## it is a matter of chance which clubs keep their young players
    directorsOfCountry ## the papers write that countries have directors, as if they were clubs
    wrongApproach ## who agrees that a player leaves to manage another team has refused it
    wrongExchangeClub ## the players whom a club would exchange are said to be the other one's
    foulPlayAward ## the fair play award goes to the club with the most cards
    rareEuropeanMatches ## a few matches in Europe count as much as many for the best player there
    strangersSkills ## a player who becomes a manager gets the skills of nobody
    mixedUpHosts ## the last country that is thought of decides who is at home in a friendly match
    overflowingTrust ## after much success the job of a manager is less safe
    overflowingDemands ## a few players ask for too much money, or for too many years
    mistakenRetirement ## who retires can take the job from another manager of the same club
  OwnPeople* = ref object
    world*: World
    market*: Market
    random*: Random ## that of the world, while the game is in the market
    display*: Display
    books*: Books
    mistakes*: set[YearMistake]
    news: News ## that nobody has read yet

proc newPeople*(world: World; display: Display; mistakes: set[YearMistake] = {}): OwnPeople =
  let news = News()
  OwnPeople(world: world, display: display, news: news, mistakes: mistakes,
            market: openMarket(Game(), world.fixturesOn, overflowingDemands in mistakes),
            books: world.openBooks(marksExchanges = markedExchanges in mistakes, news.tellMoves))

func misjudged*(people: OwnPeople): set[Misjudgement] =
  ## What stays wrong when it is judged how good a player seems.
  misjudge(forgottenPrime in people.mistakes, ignoredSkills in people.mistakes)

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
