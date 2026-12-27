## The first day of a new game: everybody gets what the official files do not say, and the clubs
## plan who is to come.

import std/sugar
import ../sim/[beginnings, completion, first_contracts, first_day, impression, injuring, market,
               moves, planning_order, profiles, squad_planning, wage_limits]
import bookkeeping, worlds

proc planAllSquads*(market: var Market; books: Books; random: var Random;
                    look: proc (club: ClubId) {.gcsafe.} = nil) =
  ## Let the clubs think about whom to sell, and then about whom to buy. The most attractive ones
  ## come first, and what they plan can change the others. `look` hears of each that will buy.
  for plan in whomToSell .. whomToBuy:
    var hasPlanned = newSeq[bool](market.game.clubs.len)
    while (let club = market.nextToPlan(hasPlanned); club.isSome):
      if plan == whomToBuy and look != nil: look(club.get)
      market.planSquad(club.get, plan, books.releaser, random)
      hasPlanned[int(club.get)] = true

proc beginTeams(world: World) =
  ## Set the date, and let all teams be complete.
  template game: untyped = world.game
  game.beginCalendar
  for id in game.clubs.ids:
    game.completeTeam(id, world.random)
    game.beginTeam(id, world.random)
    for points in world.clubAnnals[id].europeanPoints.mitems: points = game.clubs[id].europeanPoints
  game.sortByName

proc beginPlayer(world: World; market: var Market; id: PlayerId; others: Others; books: Books;
                 forgetsPrime: bool): Option[PlayerId] =
  ## Make up what is not known of somebody. Returns who else has changed.
  template game: untyped = market.game
  var player = game.complete(id, others, world.random)
  game.beginLevels(player, isNewcomer = false, world.random)
  player.level = game.seemingLevel(player, forgetsPrime)
  game.beginCondition(player, isNewcomer = false, world.random)
  let exchange = game.beginHealth(id, player, others, world.random)
  if exchange.isSome:
    game.players[exchange.get.player].ability = exchange.get.ability
    result = some(exchange.get.player)
  world.playerAnnals[id].habits = game.beginForm(player, world.random)
  game.players[id] = player
  let wayOut = game.findWayOut(player)
  if wayOut.isSome: market.release(id, wayOut.get, books)

proc beginClubs(world: World; market: var Market) =
  ## Let the managers come, the clubs train, and their players sign contracts.
  template game: untyped = market.game
  for id in game.managers.ids: game.completeManager(id, world.random)
  let keepHabits: KeepHabits = proc (id: PlayerId; place: int) =
    world.playerAnnals[id].habits.settleIn(place)
  for id in game.clubs.ids: # nobody is in the table of a division yet
    game.beginClub(id, none(TablePlace), keepHabits, world.random)
  market.lookAgain
  for id in game.players.ids:
    market.signFirstContract(id, world.random)
    game.players[id].lastPlaces = world.playerAnnals[id].habits.places

proc beginGame*(world: World; forgetsPrime: bool) =
  ## Do all of it. `forgetsPrime` leaves out the age of players in their best years, as the original
  ## does.
  world.beginTeams
  let books = world.openBooks(marksExchanges = false, tell = nil)
  world.withMarket(market):
    # Everybody is made after those before them, and like some of them.
    var profiles = collect(for id in market.game.players.ids: market.game.profile(id))
    let others = Others(count: profiles.len, look: proc (id: PlayerId): Profile =
      profiles[int(id)])
    for id in market.game.players.ids:
      let other = world.beginPlayer(market, id, others, books, forgetsPrime)
      profiles[int(id)] = market.game.profile(id)
      if other.isSome: profiles[int(other.get)] = market.game.profile(other.get)
    world.beginClubs(market)
    market.planAllSquads(books, world.random)
