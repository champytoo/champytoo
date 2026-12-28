## What the original gets wrong when players, managers and clubs choose each other, and the port
## does not. There is no original behind these games.
##
## Needs nothing of the original.

import std/[options, sequtils]
import play/days/[everybody, manager_years, year_end]
import sim/[bugs, teams]
import sim/managers/job_market
import sim/players/complaints
import sim/teams/squads
import sim/transfers/[market, reinforcements]
import ui/game_fonts
import world/worlds
import made_up_contests, quiet_display, suites

proc countLeftOut(suitors: int; kept: set[Bug]): int =
  ## How many players want to play more, if so many other clubs want each of them?
  let world = newWorld()
  world.game.today = some(Date(year: 1998, month: 2, day: 1)) # nobody complains in the first weeks
  for player in world.game.players.items.mitems:
    player.suitors = suitors
    player.level = 1 # so that nobody thinks that he is too good for his club
  var market = openMarket(world.game, nil, kept)
  var random = Random(state: 1)
  result = 0
  for id, player in market.game.players:
    if player.club.isSome and market[player.club.get].isReal and
        market.findComplaint(id, random) == some(wantsToPlay): inc result

proc findsManager(kept: set[Bug]): bool =
  ## Does somebody famous without a job come to lead his own country, if nobody else can?
  let world = newWorld()
  template game: untyped = world.game
  let country = game.specialNations[theEnglish].get
  const (someone, favorite) = (ManagerId(0), ClubId(592))
  for manager in game.managers.items.mitems: manager.hasRetired = true
  game.managers[someone] = Manager(nation: some(country), yearsInGame: 10,
                                   reputation: game.clubs[country].standing,
                                   favoriteClub: some(favorite))
  var random = Random(state: 1)
  let nothing = Inquiries(
    wasDismissed: proc (id: ManagerId): bool = false,
    wouldPlay: proc (player: PlayerId; liking: int): bool = true)
  game.chooseManager(Vacancy(team: country), nothing, random, kept) == some(someone)

proc countExpensive(kept: set[Bug]): int =
  ## How many expensive players do the clubs of the Premier League want, if all of them are rich,
  ## and every other player has such a price?
  const (funds, price) = (3e7, 2.2e7)
  let world = newWorld()
  template game: untyped = world.game
  for id in game.players.ids:
    game.players[id].isPriceFixed = int(id) mod 2 == 1
    if game.players[id].isPriceFixed: game.players[id].askingPrice = price
  let clubs = game.clubs.ids.toSeq.filterIt(
    game.clubs[it].division == some(game.famous[englishPremier]))
  for id in clubs: game.clubs[id].cash = funds
  var market = openMarket(world.game, nil, kept)
  var random = Random(state: 1)
  result = 0
  for id in clubs:
    let squad = market.club(id).squadPlayers.toSeq
    market.findReinforcements(id, squad, random)
    for wanted in market.club(id).shortlist:
      if wanted.player.isSome and market.player(wanted.player.get).isPriceFixed: inc result

proc forgetsAbroad(kept: set[Bug]): bool =
  ## Do the managers of clubs without a league that is played lose their reputation in a year? Those
  ## who win nothing at the others always do.
  let world = newWorld()
  template game: untyped = world.game
  for club in game.clubs.items.mitems:
    if club.division.isSome and game.leagues[england].divisions.contains(club.division.get):
      club.newest.season = game.season
  for manager in game.managers.items.mitems: (manager.points, manager.yearsInGame) = (0, 0)
  let before = game.managers
  let people = world.newPeople(newQuietDisplay(readGameFonts().measure), kept)
  people.onNewMarket: YearEnd(people: people).endForManagers
  var fallen, all: array[bool, int]
  for id, manager in before:
    if manager.club.isNone: continue
    let isPlayed = game.isPlayed(manager.club.get)
    inc all[isPlayed]
    if game.managers[id].reputation < manager.reputation: inc fallen[isPlayed]
  check all[false] > 0 and all[true] > 0 and fallen[true] == all[true]
  check fallen[false] in [0, all[false]]
  fallen[false] > 0

suite "the balance between clubs and people":
  test "makes a player whom others want less patient":
    const many = 3
    check countLeftOut(many, {}) > countLeftOut(0, {})
    check countLeftOut(many, {reversedPatience}) < countLeftOut(0, {reversedPatience})

  test "brings managers to the country that they like":
    check findsManager({})
    check not findsManager({reluctantManagers})

  test "keeps a rich club from liking a price for being high":
    check 4 * countExpensive({}) < 3 * countExpensive({temptingPrices})

  test "lets managers keep their reputation where no league is played":
    check not forgetsAbroad({})
    check forgetsAbroad({forgottenManagers})
