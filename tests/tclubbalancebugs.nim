## What the original gets wrong when players, managers and clubs choose each other, and the port
## does not. There is no original behind these games.
##
## Needs nothing of the original.

import std/options
import sim/[bugs, complaints, job_market, market]
import world/worlds
import made_up_contests, suites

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

suite "the balance between clubs and people":
  test "makes a player whom others want less patient":
    const many = 3
    check countLeftOut(many, {}) > countLeftOut(0, {})
    check countLeftOut(many, {reversedPatience}) < countLeftOut(0, {reversedPatience})

  test "brings managers to the country that they like":
    check findsManager({})
    check not findsManager({reluctantManagers})
