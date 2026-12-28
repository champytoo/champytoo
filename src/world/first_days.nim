## The first day of a new game: everybody gets what the official files do not say, and the clubs
## plan who is to come.

import std/sugar
import ../play/days/squad_plans
import ../sim/matches/injuring
import ../sim/start/[beginnings, completion, first_contracts, first_day, profiles]
import ../sim/transfers/[market, moves, wage_limits]
import bookkeeping, worlds

proc beginTeams(world: World) =
  ## Set the date, and let all teams be complete.
  template game: untyped = world.game
  game.beginCalendar
  for id in game.clubs.ids:
    game.completeTeam(id, world.random)
    game.beginTeam(id, world.random)
    for points in world.clubAnnals[id].europeanPoints.mitems: points = game.clubs[id].europeanPoints
  game.sortByName

proc beginPlayer*(world: World; market: var Market; id: PlayerId; others: Others; books: Books;
                  isNewcomer: bool; misjudged: set[Misjudgement];
                  random: var Random): Option[PlayerId] =
  ## Make up what is not known of somebody who comes into the game. Returns who else has changed.
  template game: untyped = market.game
  var player = game.complete(id, others, market.kept, random)
  let beginning = game.begin(id, player, others, isNewcomer, misjudged, random)
  result = none(PlayerId)
  if beginning.exchange.isSome:
    let (other, ability) = (beginning.exchange.get.player, beginning.exchange.get.ability)
    game.players[other].ability = ability
    result = some(other)
  world.playerAnnals[id].habits = beginning.habits
  player.lastPlaces = beginning.habits.places
  game.players[id] = player
  if beginning.wayOut.isSome: market.release(id, beginning.wayOut.get, books)

proc beginClubs(world: World; market: var Market) =
  ## Let the managers come, the clubs train, and their players sign contracts.
  template game: untyped = market.game
  for id in game.managers.ids: game.completeManager(id, world.random)
  let keepHabits: KeepHabits = proc (id: PlayerId; place: int) =
    world.playerAnnals[id].habits.settleIn(place)
  for id in game.clubs.ids: # nobody is in the table of a division yet
    game.beginClub(id, none(TablePlace), keepHabits, market.kept, world.random)
  market.lookAgain
  for id in game.players.ids:
    market.signFirstContract(id, world.random)
    game.players[id].lastPlaces = world.playerAnnals[id].habits.places

proc beginGame*(world: World; misjudged: set[Misjudgement]; kept: set[Bug]) =
  ## Do all of it. What is `misjudged` stays wrong, and so do the bugs that are `kept`.
  world.beginTeams
  let books = world.openBooks(marksExchanges = false, tell = nil)
  world.withMarket(market):
    market.kept = kept
    # Everybody is made after those before them, and like some of them.
    var profiles = collect(for id in market.game.players.ids: market.game.profile(id))
    let others = Others(count: profiles.len, look: proc (id: PlayerId): Profile =
      profiles[int(id)])
    for id in market.game.players.ids:
      let other = world.beginPlayer(market, id, others, books, isNewcomer = false,
                                    misjudged, world.random)
      profiles[int(id)] = market.game.profile(id)
      if other.isSome: profiles[int(other.get)] = market.game.profile(other.get)
    world.beginClubs(market)
    market.planAllSquads(books.releaser, world.random)
