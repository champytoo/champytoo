## What the original gets wrong about clubs, their boards and their money, and the port does not.
##
## Needs nothing of the original.

import std/[options, sequtils]
import helpers/[displays, invented_worlds, suites]
import play/doors
import play/competitions/[competitions_today, league_days, organizer, season_outcomes]
import play/days/[everybody, season_end]
import play/managers/job_days
import sim/[bugs, teams]
import sim/clubs/finances
import sim/competitions/outcomes
import sim/managers/[boards, job_market]
import sim/players/reports
import sim/teams/squads
import sim/transfers/[market, squad_planning, wages]
import ui/lettering
import world/[creation, game_store, jobs, match_traces, worlds]

# --- Choosing each other ---
# What the original gets wrong when players, managers and clubs choose each other, and the port
# does not. There is no original behind these games.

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

proc countCrowds(isFriendly: bool; kept: set[Bug]): int =
  ## How many crowds does a club remember after a match at home, when it thinks about its ground?
  let world = newWorld()
  var contest = newContest({})
  if isFriendly: contest.match.competition = some(contest.game.friendlies[0])
  world.fillGround(contest, kept)
  world.clubAnnals[contest.match.venue].season.records.crowds.matches

proc listAndLeave(kept: set[Bug]): seq[(TransferStatus, bool)] =
  ## A person lists one player for sale and one for loan, sets the price of a third one, and leaves
  ## the club, which another one has asked to go away from. What do others find there then?
  let world = newWorld()
  let club = world.clubsOf(englishPremier)[0]
  world.letJoin(club)
  let members = world.game.clubs[club].squad[0 .. 3].mapIt(it.get)
  for i, status in [forSale, forLoan, TransferStatus.undecided, wantsToGo]:
    world.game.players[members[i]].transferStatus = status
  world.game.players[members[2]].isPriceFixed = true
  world.resign(club, kept)
  members.mapIt((world.game.players[it].transferStatus, world.game.players[it].isPriceFixed))

proc countListed(kept: set[Bug]): int =
  ## A country calls up two players whom their clubs have listed, and gets a new manager. How many
  ## of the two are listed then?
  let world = newWorld()
  template game: untyped = world.game
  let country = game.specialNations[theEnglish].get
  let players = game.clubs[world.clubsOf(englishPremier)[0]].squad[0 .. 1].mapIt(it.get)
  for i, status in [forSale, forLoan]:
    game.players[players[i]].transferStatus = status
    game.clubs[country].squad[i] = some(players[i])
  game.clubs[country].squadSize = players.len
  let manager = game.clubs[world.clubsOf(englishPremier)[1]].manager.get
  world.dismiss(country, kept)
  world.engage(country, manager, kept)
  players.countIt(game.players[it].transferStatus in {forSale, forLoan})

suite "the balance between clubs and people":
  test "does not let friendly matches decide whether a club builds":
    check countCrowds(isFriendly = true, {}) == 0
    check countCrowds(isFriendly = true, {friendlyCrowds}) == 1
    check countCrowds(isFriendly = false, {}) == 1

  test "does not let a person leave a club for others to empty":
    const stays = TransferStatus.undecided
    check listAndLeave({}) == @[(stays, false), (stays, false), (stays, false), (wantsToGo, false)]
    check listAndLeave({leaversLists}) ==
      @[(forSale, false), (forLoan, false), (stays, true), (wantsToGo, false)]

  test "keeps players on the lists of their clubs when their country gets a new manager":
    check countListed({}) == 2
    check countListed({unlistedInternationals}) == 0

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

# --- Boards ---
# What the original does wrongly about boards, and the port does not. There is no original behind
# these games.

const
  someClub = ClubId(592)
  matchesLeft = 125 ## to prove himself, for a manager who then wins another cup
  someDays = 50 ## A board that wants another manager parts with him on one of seven.

proc newWorld(): World =
  newInventedWorld()

proc praise(club: var Club; confidence, trust: int) =
  (club.confidence, club.pastConfidence, club.trust) = (confidence, 0, trust)

proc findSecurityAfterCup(overflows: bool): int =
  ## How safe is the job of a manager who has won almost too much, and then a cup?
  let world = newWorld()
  template club: untyped = world.game.clubs[someClub]
  club.matchesToProve = matchesLeft
  var random = Random(state: 1)
  discard world.game.winCup(someClub, world.game.famous[faCup], random)
  club.praise(confidence = 7345, trust = 8250)
  world.game.security(someClub, overflows)

proc keepsManager(kept: set[Bug]): bool =
  ## Does Spain keep the manager with whom it has won for two years?
  let world = newWorld()
  let spain = world.game.leagues[spain].nations[0]
  template country: untyped = world.game.clubs[spain]
  country.matchesToProve = 26
  country.monthsInCharge = 37
  country.praise(confidence = 4289, trust = 10000)
  world.game.today = some(Date(year: 1999, month: 8, day: 1))
  let display = newQuietDisplay(readGameFonts().measure)
  let people = newPeople(world, display, kept)
  let manager = country.manager
  for day in 1 .. someDays:
    inc world.game.daysPlayed
    people.letBoardsDecide
    if country.manager != manager: return false
  true

suite "matches in which a manager can prove himself":
  test "are counted however many they are":
    let world = newWorld()
    var random = Random(state: 1)
    template club: untyped = world.game.clubs[someClub]
    club.matchesToProve = matchesLeft
    for cup in 1 .. 50: discard world.game.winCup(someClub, world.game.famous[faCup], random)
    check club.matchesToProve > 256
    let reopened = readSavedGame(world.toSavedGame("many"))
    check reopened.game.clubs[someClub].matchesToProve == club.matchesToProve

  test "are mended in a game of the original, which had too little room for them":
    let world = newWorld()
    world.game.clubs[someClub].matchesToProve = -126
    world.game.mendTrials
    check world.game.clubs[someClub].matchesToProve == 130

suite "bugs of boards":
  test "are fixed: another cup does not make a job at a club less safe":
    check findSecurityAfterCup(overflows = false) > 7345
    check findSecurityAfterCup(overflows = true) < 7345

  test "are fixed: a country keeps the manager who has won most":
    check keepsManager({})
    check not keepsManager({overflowingTrust})

# --- Money ---
# What the original pays to the wrong clubs, or not at all, and the port does not. There is no
# original behind these games.

type
  League = object
    ## A league that has not begun, and all that it pays.
    organizer: Organizer
    division: CompetitionId
    payments: ref seq[(ClubId, float)]

const
  (premierMoney, scottishMoney) = (5e6, 2.5e5)
  wins = 10

proc newLeague(country: Country; division: FamousCompetition; kept: set[Bug] = {}): League =
  let world = newInventedWorld({country})
  let (display, doors, payments) = (newQuietDisplay(readGameFonts().measure), newDoors(),
                                    new seq[(ClubId, float)])
  doors.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
    payments[].add (team, amount)
  let organizer = world.newOrganizer(display, doors, kept)
  organizer.playToday # which begins the season
  payments[].setLen(0)
  League(organizer: organizer, division: world.game.famous[division], payments: payments)

template club(league: League; line: int): ClubId =
  league.organizer.tableOf(league.division).lines[line].club

proc pointsOf(league: League; club: ClubId): int =
  ## What the manager of a club has earned.
  template game: untyped = league.organizer.world.game
  game.managers[game.clubs[club].manager.get].points

proc goUpAsChampion(isPromotedFirst: bool; kept: set[Bug] = {}): tuple[money: float; points: int] =
  ## What a club of England's First Division and its manager get for the title.
  let league = newLeague(england, englishFirst, kept)
  let spot = Spot(competition: league.division, line: 0)
  let club = league.club(0)
  let before = league.pointsOf(club)
  if isPromotedFirst: league.organizer.winPromotion(spot)
  league.organizer.winLeague(spot)
  league.organizer.winPromotion(spot)
  result = (0.0, league.pointsOf(club) - before)
  for (receiver, amount) in league.payments[]:
    check receiver == club
    result.money += amount

proc shareTitle(kept: set[Bug] = {}): tuple[clubs: seq[ClubId]; amounts: seq[float]; notes: int] =
  ## Who gets the first two shares if two clubs of Italy have the same points, and in how many
  ## careers of their two managers that is written.
  let league = newLeague(italy, italianFirst, kept)
  for line in league.organizer.tableOf(league.division).lines.mitems: line.points = wins
  league.organizer.payForPlaces(league.division, isShared = true)
  let clubs = [league.club(0), league.club(1)]
  for (club, amount) in league.payments[][0 .. 1]:
    result.clubs.add club
    result.amounts.add amount
  let world = league.organizer.world
  for club in clubs:
    let notes = world.managerNotes[world.game.clubs[club].manager.get]
    if notes.len > 0 and notes[0].event == finishedLeague and notes[0].number == 1:
      inc result.notes
  check result.clubs[0] == clubs[0]

proc limitOfNewcomer(kept: set[Bug]): tuple[limit, ofRelegated, own: float] =
  ## What a club that comes into England's lowest division may pay a player, and what the one that
  ## went down and itself can afford.
  let league = newLeague(england, englishThird, kept)
  let world = league.organizer.world
  let before = world.clubsOf(englishThird)
  let relegated = league.club(23)
  league.organizer.relegate(Spot(competition: league.division, line: 23))
  let newcomer = world.clubsOf(englishThird).filterIt(it notin before)[0]
  func afford(club: ClubId): float = world.game.affordableWage(club, none(TablePlace), kept)
  (world.game.clubs[newcomer].wageLimit, relegated.afford, newcomer.afford)

suite "money of the leagues":
  test "goes to the Premier Division of Scotland, and not to the First":
    let game = newLeague(scotland, scottishPremier).organizer.world.game
    let (premier, first) = (game.famous[scottishPremier], game.famous[scottishFirst])
    check game.moneyFor(premier, {}) == scottishMoney
    check game.moneyFor(first, {}) == 0
    check game.moneyFor(premier, {wrongScottishMoney}) == 0
    check game.moneyFor(first, {wrongScottishMoney}) == scottishMoney

  test "is paid once to a champion who goes up, whatever is certain first":
    let titleFirst = goUpAsChampion(isPromotedFirst = false)
    check titleFirst.money == premierMoney
    check titleFirst.points > 0
    check goUpAsChampion(isPromotedFirst = true) == titleFirst
    check goUpAsChampion(isPromotedFirst = false, {unpaidChampions}) == (0.0, titleFirst.points)
    check goUpAsChampion(isPromotedFirst = true, {unpaidChampions}) == (premierMoney, 0)

  test "is paid to both clubs that still play for a title":
    let shared = shareTitle()
    check shared.clubs[0] != shared.clubs[1]
    check shared.amounts[0] == shared.amounts[1]
    check shared.notes == 2
    let uneven = shareTitle({unevenSharedTitle})
    check uneven.clubs[0] == uneven.clubs[1]
    check uneven.notes == 1

  test "sets the limit for wages of a club that comes from below by what it can pay itself":
    let now = limitOfNewcomer({})
    check now.limit == now.own
    let before = limitOfNewcomer({limitOfRelegated})
    check before.limit == before.ofRelegated
    check before.limit != before.own
