## The first day of a new game, in the place of the original's routine: everybody gets what the
## official files do not say, and the clubs plan who is to come.

import std/[options, sugar]
import original_saves/[addresses, fixture_reader, original_memory]
import sim/[completion, first_contracts, first_day, fixtures, games, habits, market, moves,
               profiles, random]
import beginnings_bridge, computer, live_books, live_game, live_random, live_tables, market_bridge,
    saving_bridge
from sim/impression import Misjudgement

const
  calendarAt = 0x8BC5D0'u32.listed ## the weekday of each date until the next summer
  monthsOfDay = 13
  daysInCalendar = 365
  (pointsAt, pointYears) = (0x81'u32, 6) ## in a club: what it won in Europe, and so in older years
  offeredClubAt = 0xA3AF76'u32.listed
  nobody = -1'i16
  clubsByNameAt = 0x1E8EC0'u32.listed
  (dayAt, monthAt, yearAt) = (0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed)
  weekdayAt = 0xA44970'u32.listed ## 1 is Sunday
  (seasonAt, firstSeasonAt) = (0xA44975'u32.listed, 0xA44976'u32.listed)
  seasonsBegunAt = 0xA44978'u32.listed
  usualRatingAt = 0xA3AF78'u32.listed
  firstYear = 1900

proc writeCalendar(memory: OriginalMemory) =
  var date = startDate
  for _ in 1 .. daysInCalendar:
    let place = Address(date.day * monthsOfDay + date.month)
    memory.write(calendarAt + place, uint8(ord(date.weekday) + 1))
    date = date.dayAfter

proc writeFacts(memory: OriginalMemory; game: Game) =
  let today = game.today.get
  for (place, number) in [(dayAt, today.day), (monthAt, today.month),
                          (yearAt, today.year - firstYear), (weekdayAt, ord(game.weekday) + 1),
                          (seasonAt, game.season - firstYear),
                          (firstSeasonAt, game.firstSeason - firstYear),
                          (seasonsBegunAt, game.seasonsBegun)]:
    memory.write(place, uint8(number))
  memory.write(usualRatingAt, int16(game.usualRating))
  for i, id in game.clubsByName: memory.write(clubsByNameAt + Address(2 * i), int16(id))

proc storeTeams(memory: OriginalMemory; game: Game) =
  ## Let the original know the date and the teams, with what the port does not keep of these.
  memory.writeCalendar
  memory.writeFacts(game)
  for competition in [worldCup, worldCupPlayoffs, europeanChampionship]:
    let id = game.famous[competition]
    memory.writeCompetition(id, game.competitions[id])
  for id, club in game.clubs:
    memory.writeClub(id, club)
    let start = id.placeOf.address
    for year in 1 ..< pointYears:
      memory.write(start + pointsAt + Address(4 * year), int32(club.europeanPoints))

proc beginTeams(memory: OriginalMemory; random: var Random): Market =
  ## Set the date, let all teams be complete, and open the market.
  var game = memory.readGame
  game.beginCalendar
  for id in game.clubs.ids:
    game.completeTeam(id, random)
    game.beginTeam(id, random)
  game.sortByName
  memory.storeTeams(game)
  openMarket(game, proc (date: Date; club: Option[ClubId]): seq[Fixture] =
    memory.readFixtures(date, club))

proc beginPlayers(computer: Computer; market: var Market; misjudged: set[Misjudgement];
                  random: var Random) =
  ## Make up what is not known of anybody. The later ones are made after those before them too.
  let memory = computer.memory
  let books = computer.openBooks
  template players: untyped = market.game.players
  var profiles = collect(for id in players.ids: memory.readProfile(id))
  let others = Others(count: profiles.len, look: proc (id: PlayerId): Profile = profiles[int(id)])
  for id in players.ids:
    let player = market.game.complete(id, others, random)
    let beginning = memory.begin(market.game, id, player, others, isNewcomer = false,
                                 misjudged, random)
    memory.refresh(id, players[id])
    if beginning.wayOut.isSome: market.release(id, beginning.wayOut.get, books)
    profiles[int(id)] = memory.readProfile(id)
    if beginning.exchange.isSome:
      let (other, ability) = (beginning.exchange.get.player, beginning.exchange.get.ability)
      profiles[int(other)] = memory.readProfile(other)
      players[other].ability = ability # the memory does not know yet if he was released

proc beginClubs(memory: OriginalMemory; market: var Market; random: var Random) =
  ## Let the managers come, the clubs train, and their players sign contracts.
  template game: untyped = market.game
  for id in game.managers.ids: game.completeManager(id, random)
  let keepHabits: KeepHabits = proc (id: PlayerId; place: int) =
    {.cast(noSideEffect).}:
      var habits = memory.readHabits(id)
      habits.settleIn(place)
      memory.writeHabits(id, habits)
  for id in game.clubs.ids:
    game.beginClub(id, memory.readStanding(game, id), keepHabits, random)
  market.lookAgain
  for id in game.players.ids: market.signFirstContract(id, random)
  for id, club in game.clubs: memory.writeClub(id, club)
  for id, manager in game.managers: memory.writeManager(id, manager)
  for id, player in game.players: memory.writePlayer(id, player)

proc beginGame*(computer: Computer; misjudged: set[Misjudgement]; overflowsDemands: bool) =
  ## Do all of it, and save the game.
  let memory = computer.memory
  var random = memory.readRandom
  var market = memory.beginTeams(random)
  market.overflowsDemands = overflowsDemands
  computer.beginPlayers(market, misjudged, random)
  memory.beginClubs(market, random)
  memory.writeRandom(random)
  computer.call(planAllSquadsAt, noRegisters)
  computer.saveSilently
  memory.write(offeredClubAt, nobody)
