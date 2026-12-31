## What the original gets wrong about the squads of clubs and countries, and ChampyToo does not. It
## also tests what the person of a country hears of the players on its shortlist. There is no
## original behind these games.

import std/[options, sequtils]
import helpers/[differences, displays, invented_worlds, suites]
import play/[doors, everybody]
import play/days/football_year
import play/transfers/[signing, trade]
import sim/countries/national_squads
import sim/players/[profiles, reports]
import sim/start/missing_facts
import sim/teams
import sim/teams/squads
import sim/transfers/[bids, contract_days, shortlists, squad_planning]
import ui/[display, lettering]
import world/[creation, player_facts, worlds]

const
  someone = PlayerId(0)
  buyer = ClubId(592) ## of Portugal
  tooMany = 6 ## loans
  (poor, weak) = (5, 20) ## an attribute, and how good somebody is
  spares = 25 ## players

proc newPeople(country: Country; kept: set[Bug]): People =
  ## The people of a new game.
  let world = newInventedWorld({country})
  newPeople(world, newQuietDisplay(readGameFonts().measure), kept)

template game(people: People): untyped = people.world.game

proc joinReserves(kept: set[Bug]): bool =
  ## Do the reserves keep a player whom his club wanted to lend?
  let people = newPeople(spain, kept)
  let club = people.game.players[someone].club.get
  people.game.clubs[club].reserves = some(buyer)
  people.game.clubs[buyer].isReserveTeam = true
  people.game.players[someone].transferStatus = forLoan
  people.onNewMarket:
    people.market.moveToReserves(someone, people.books, people.random)
    result = people.market.leaveReserves(someone).aftermath != isReleased

func findClub(game: Game): ClubId =
  ## A club of England's First Division.
  for id, club in game.clubs:
    if club.division == some(game.famous[englishFirst]): return id
  raise newException(ValueError, "nobody plays there")

proc planSquad(people: People; club: ClubId): seq[PlayerId] =
  ## Let a club think about everybody. Returns who is left.
  people.onNewMarket:
    people.market.planSquad(club, everything, people.books.releaser, people.random)
  people.game.clubs[club].squadPlayers.toSeq

proc thinkAboutSpares(kept: set[Bug]): bool =
  ## Does a club still have as many players as it should if they were all worth nothing?
  let people = newPeople(england, kept)
  let club = people.game.findClub
  for id in people.game.clubs[club].squadPlayers.toSeq:
    template player: untyped = people.game.players[id]
    (player.settled, player.reputation, player.potential, player.level) = (-50, 1, 1, 1)
    (player.ability, player.transferStatus) = (1, forSale)
    player.born.year = 1967
  let least = people.game.competitions[people.game.famous[englishFirst]].leastSquad
  people.planSquad(club).len >= least

proc replacesStranger(kept: set[Bug]): bool =
  ## A club has to release one of its first eleven, who has no work permit. Does it look for
  ## somebody to take his place, as if he were still there?
  let people = newPeople(england, kept)
  let club = people.game.findClub
  let first = people.game.clubs[club].squad[0].get
  template player: untyped = people.game.players[first]
  (player.settled, player.level, player.hasWorkPermit) = (100, 1, false)
  (player.transferStatus, people.game.clubs[club].cash) = (TransferStatus.undecided, 1e8)
  let members = people.planSquad(club)
  check first notin members
  people.game.clubs[club].shortlist.toSeq.anyIt(it.insteadOf == some(first))

proc askForLoan(kept: set[Bug]): Hindrance =
  ## What is in the way of a club that has borrowed more players this season than it may?
  let people = newPeople(england, kept)
  people.game.clubs[buyer].borrowedThisSeason = tooMany
  people.game.players[someone].isOnLoan = false
  people.game.players[someone].positions[goalkeeper] = 2 # whom any club may lend
  people.game.clubs[people.game.clubs[buyer].nation.get].bidInterval = 1
  people.onNewMarket:
    result = people.market.findHindrance(Approach(player: someone, buyer: buyer, isLoan: true))

proc raiseTechnique(kept: set[Bug]): int =
  ## What becomes of the technique of somebody whose attributes are all poor?
  var player = Player(ability: weak, potential: weak)
  for value in player.attributes.mitems: value = poor
  let others = Others(count: spares, look: proc (id: PlayerId): Profile =
    Profile(attributes: player.attributes))
  var random = Random(state: 1)
  player.completeAttributes(someone, others, isNewGame = true, kept, random)
  player.attributes[technique]

proc replaceThree(kept: set[Bug]): int =
  ## Three players of England withdraw, and the first one who comes for them is from the under 21
  ## team. How many does that team miss then?
  let people = newPeople(england, kept)
  template game: untyped = people.game
  let country = game.nationOf(england)
  let young = game.findYoungTeam(country)
  let members = game.players.ids.toSeq.filterIt(game.players[it].nation == some(country))
  let matches = Matches(team: country, country: country, count: 1, days: 1)
  for id in members: (game.players[id].callUp, game.players[id].reputation) = (notCalledUp, weak)
  game.clubs[country].missing = 3
  let best = members.filterIt(game.players[it].positions[goalkeeper] == 0)[0]
  game.players[best].callUp = inUnder21Team
  (game.players[best].reputation, game.players[best].settled) = (200, 100)
  game.players[best].born.year = 1970
  var random = Random(state: 1)
  let replacements = game.replaceMissing(matches, members, young, kept, random)
  check replacements.players.len == 3 and replacements.players[0] == best
  game.clubs[young.get].missing

suite "bugs about squads":
  test "do not let the reserves release whom the club would lend":
    check joinReserves({})
    check not joinReserves({releasedReserves})

  test "do not leave a club with too few players":
    check thinkAboutSpares({})
    check not thinkAboutSpares({miscountedSquads})

  test "do not let a club look for somebody better than a player who has gone":
    check not replacesStranger({})
    check replacesStranger({miscountedSquads})

  test "do not lift the limit of loans for those who are beyond it":
    check askForLoan({}) == tooManyLoans
    check askForLoan({skippedLoanLimit}) == nothingHinders

  test "do not leave the technique of a weak player as it was":
    check raiseTechnique({}) > poor
    check raiseTechnique({lowTechnique}) == poor

  test "do not call up more young players than have left for the first team":
    check replaceThree({}) == 1
    check replaceThree({extraYoungsters}) == 3

# --- Shortlists of countries ---

const daysBeforeSquad = 21 ## Later the person has to name a squad, and nobody does that here.

func listEnglishmen(world: World): seq[PlayerId] =
  ## One of each club in the Premier League, as far as there are any.
  result = @[]
  for club in world.clubsOf(englishPremier):
    let known = world.game.clubs[club].squadPlayers.toSeq.filterIt(
      world.game.players[it].nation == some(world.game.nationOf(england)))
    if known.len > 0: result.add known[0]

proc countRestless(isOnShortlist: bool; kept: set[Bug]): int =
  ## How many players want to play more, if only their country has them on its shortlist?
  let world = newInventedWorld()
  world.game.today = some(Date(year: 1998, month: 2, day: 1)) # nobody complains in the first weeks
  let country = world.game.nationOf(england)
  result = 0
  for id, player in world.game.players.items.mpairs:
    if player.nation != some(country) or player.club.isNone: continue
    (player.level, player.suitors) = (1, 0) # so that nobody thinks that he is too good for his club
    if isOnShortlist:
      world.game.putOnShortlist(country, 0, ShortlistPlace(player: some(PlayerId(id))),
                                world.random)
    if world.findComplaint(PlayerId(id), kept) == some(wantsToPlay): inc result
    world.game.clearShortlist(country)

proc leadEngland(preferences: set[Preference]): People =
  ## Clubs would sell players whom the person of the country has on the shortlist.
  let world = newInventedWorld()
  let country = world.game.nationOf(england)
  world.letJoin(country)
  for number, id in world.listEnglishmen:
    if number == shortlistSize: break
    world.game.players[id].transferStatus = forSale
    world.game.putOnShortlist(country, number, ShortlistPlace(player: some(id)), world.random)
  let display = newQuickWatcher()
  display.settings.preferences = preferences
  newPeople(world, display)

proc hasHeard(people: People; news: string): bool = QuickWatcher(people.display).hasRead(news)

proc playWeeks(people: People) =
  ## Let clubs bid for them.
  let year = people.newWorldYear(newDoors())
  let last = people.game.today.get.daysLater(daysBeforeSquad)
  year.goOnAfterStart(isSavedGame = false)
  year.playUntil(proc (step: DayStep): bool = people.game.today.get == last)

proc sellByTribunal(people: People) =
  ## Let one of them go to a club with which his own one did not agree.
  let id = people.world.listEnglishmen[0]
  let bid = Bid(club: buyer, kind: contractEnding, value: 1, isForced: true,
                contract: some(Contract(wage: 1000)))
  people.world.deals = @[Deal(player: id, stage: playerSigns, bids: @[bid])]
  let trade = people.newTrade
  trade.look
  var day = DealDay(display: people.display, trade: trade, deal: people.world.deals[0])
  day.complete(0, rejected = @[])
  check people.game.players[id].club == some(buyer)

suite "the shortlist of a country":
  test "does not make players restless":
    check countRestless(isOnShortlist = true, {}) == countRestless(isOnShortlist = false, {})
    check countRestless(isOnShortlist = true, {unsettlingCountries}) >
      countRestless(isOnShortlist = false, {unsettlingCountries})

  for (event, news, letItHappen) in [("bids", "Approach For", playWeeks),
                                     ("the fee of a tribunal", "Agrees To", sellByTribunal)]:
    test "brings news of " & event & " only if the person wants that, and changes nothing else":
      let (loud, quiet) = (leadEngland({}), leadEngland({quietCountries}))
      for people in [loud, quiet]: people.letItHappen
      check loud.hasHeard(news) and not quiet.hasHeard(news)
      check findDifference(loud.game, quiet.game) == ""
      check findDifference(loud.world.deals, quiet.world.deals) == ""
      check loud.world.random == quiet.world.random
