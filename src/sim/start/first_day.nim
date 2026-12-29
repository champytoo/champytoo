## The first day of a new game: everybody gets what the databases do not say, such as contracts.

import std/[options, sugar]
import ../[bugs, calendar, games, lists, random, teams]
import ../clubs/finances
import ../matches/matches
import ../teams/[formations, lineups, selection, squads]
import ../transfers/[market, transfer_windows, wages]

# --- First contracts ---
# The contracts that players have when a game begins. Of some the database knows since when and
# until when they last; the others are made up.

const
  lastDays = 29 ## of a month are never drawn
  mostExtraYears = 3
  leastYears = 2 ## that a contract lasts
  fullSettled = 50
  june = 6

func drawEnd(market: Market; player: Player; years: int; random: var Random): Date =
  ## When a contract ends that is known to last so many years, or not even that.
  let year = if player.joined.isSome:
               max(player.joined.get.year + years, market.game.season + 1 + random.below(3))
             else:
               market.today.year + 1 + ord(player.transferStatus == keptByClub) +
                 random.below(years)
  Date(day: player.aging mod 15 + 1, month: june, year: year)

func demandFirstContract(market: Market; id: PlayerId; club: ClubId;
                         random: var Random): Contract =
  ## What a player has got from his club, without its limits.
  template player: untyped = market.game.players[id]
  result.wage = roundDown(market.demandWage(id, club))
  if player.joined.isSome:
    result.joined = player.joined
    result.joined.get.day = random.below(lastDays)
  var years = 0
  if player.contractEnds.isSome:
    result.ends = player.contractEnds
    result.ends.get.year = max(result.ends.get.year, market.today.year + 1)
  else:
    years = market.countYears(player, player.findOutlook,
                              extraYears = random.below(mostExtraYears + 1))
    result.ends = some(market.drawEnd(player, years, random))
  result.bonuses = market.demandBonuses(player, club)
  result.clauses = market.demandClauses(player, club, years)

func payDemand(market: Market; club: ClubId; demand, limit: float): float =
  ## What a club pays of what a player wants: the rich ones all of it.
  const (fortune, perStanding) = (34e6, 1e5)
  let enough = fortune - perStanding * float(market[club].standing)
  if market[club].funds > enough: demand else: min(demand, limit)

func drawArrival(player: Player; today: Date; random: var Random): Date =
  ## When a player came of whom that is not known: mostly between two seasons.
  const (days, summer, halfYear) = (30, 6, 7)
  func drawWinter(random: var Random): int = random.below(3) + 1
  result.day = random.below(days) + 1
  result.month = if random.isOneIn(3): random.drawWinter else: summer + random.below(halfYear)
  result.year = today.year - 1 - random.below(3)
  if player.transferStatus == keptByClub:
    result.month = if random.isOneIn(2): june else: random.drawWinter
    result.year = today.year

func isNewcomer(player: Player; today: Date): bool =
  ## Has he come so lately that his club does not think of selling him?
  player.joined.get.monthsUntil(today) < 6 + player.settled * 3 div fullSettled

func signFirstContract*(market: var Market; id: PlayerId; random: var Random) =
  ## Give a player a contract with his club. Those who have none are free to go.
  template player: untyped = market.game.players[id]
  let (club, today) = (player.club.get, market.today)
  if some(club) in [market.game.freeTransfer, market.game.schoolboy, market.game.retired]:
    player.isContractOver = true
    return
  let limit = roundDown(market.limitWage(id, club, random))
  var contract = market.demandFirstContract(id, club, random)
  contract.wage = market.payDemand(club, contract.wage, limit)
  player.wage = contract.wage
  player.joined = contract.joined
  player.contractEnds = contract.ends
  player.bonuses = contract.bonuses
  player.clauses = contract.clauses
  player.isContractOver = false
  player.daysOutOfContract = 0
  player.offer = none(Contract)
  if player.joined.isNone: player.joined = some(player.drawArrival(today, random))
  else:
    player.contractEnds.get.year = max(player.joined.get.year + leastYears,
                                       player.contractEnds.get.year)
    if player.isNewcomer(today): player.transferStatus = keptByClub

# --- First day ---
# The first day of a new game: teams and managers get what the databases do not say about them, and
# each club a first team that has played together for long.

const
  startDate = Date(year: 1997, month: 7, day: 16)
  firstRating = 676 ## of a player in a match, in hundredths
  grades = 1 .. 20
  usualReputation = 5
  usualCapacity = 10_000
  usualFormation = 10
  usualStyle = 1
  mostStyle = 3
  (dark, light) = (0x87, 0x81) ## colors for a team without any
  funds = 1e5 .. 5e7 ## what a club can have at first
  confidenceInNobody = 6000 ## of a board without a manager
  talents = 200 ## that a manager can have
  unknownFame = 100 ## at most, of a manager of whom nothing is known
  longestCareer = 40
  minorTeamsWages = 100.0
  settledTeams = [100, 50] ## how settled the first eleven are, and those who would come next

type KeepHabits* = proc (id: PlayerId; place: int) {.noSideEffect, gcsafe.}
  ## Note that a player has always played at a place of a formation.

func beginCalendar*(game: var Game) =
  ## Set the date. The next World Cup will be in France, and the next European Championship in the
  ## Netherlands.
  game.today = some(startDate)
  game.weekday = startDate.weekday
  game.season = startDate.year
  game.firstSeason = startDate.year
  game.seasonsBegun = 1
  game.usualRating = firstRating
  for (competition, country) in [(worldCup, france), (worldCupPlayoffs, france),
                                 (europeanChampionship, netherlands)]:
    game.competitions[game.famous[competition]].host = some(game.leagues[country].nations[0])

func fillGround(club: var Club) =
  if club.capacity notin 1000 .. 200_000: club.capacity = usualCapacity
  if club.seats notin 0 .. club.capacity: club.seats = club.capacity
  if club.following notin grades: club.following = club.capacity * 3 div 4000

func fillStyle(own: var (Club | Manager); others: Option[Club]) =
  ## Somebody without a style of his own likes that of his club, and a club that of its country.
  template takeOver(field, known: untyped; usual: int) =
    if own.field notin known and others.isSome: own.field = others.get.field
    if own.field notin known: own.field = usual
  takeOver(formation, 0 .. allFormations.high, usualFormation)
  takeOver(style, 0 .. mostStyle, usualStyle)

func fillColors(colors: var Colors; text, background: int) =
  if colors.text < 0: colors.text = text
  if colors.background < 0: colors.background = background

func completeTeam*(game: var Game; id: ClubId; random: var Random) =
  ## Fill in what the database leaves out, or cannot be right.
  template club: untyped = game.clubs[id]
  let country = if club.nation.isSome: some(game.clubs[club.nation.get]) else: none(Club)
  club.fillGround
  if club.reputation notin grades: club.reputation = usualReputation
  if club.blend notin grades:
    club.blend = club.reputation + random.below(grades.b + 1 - club.reputation)
  club.fillStyle(country)
  club.homeColors.fillColors(dark, light)
  club.awayColors.fillColors(light, dark)
  if club.isNational:
    if club.leagueStandard notin grades: club.leagueStandard = club.reputation
  elif game.isPlayed(id) and club.cash notin funds.a .. funds.b:
    club.cash = funds.a

func guessRecord(game: var Game; id: ClubId) =
  ## The dearest player that a team may have bought, by how good the leagues of its country are.
  template club: untyped = game.clubs[id]
  if club.transferRecord != 0 or club.isUnder21 or club.isReserveTeam or not game.isReal(id): return
  let usual = club.leagueStandard * 180_000 + 200_000
  if club.isNational:
    club.transferRecord = float(usual)
    return
  template country: untyped = game.clubs[game.clubs[id].nation.get]
  club.transferRecord = float(max(usual, 1000) * country.leagueStandard div 10)
  country.transferRecord = max(country.transferRecord, club.transferRecord)

func beginTeam*(game: var Game; id: ClubId; random: var Random) =
  ## Give a team what every team has at the beginning.
  template club: untyped = game.clubs[id]
  club.personality = random.below(personalities)
  if club.manager.isNone: club.confidence = confidenceInNobody
  club.trust = club.confidence
  club.pastConfidence = if club.isNational: 0 else: club.confidence
  for place in club.shortlist.mitems: place = ShortlistPlace(importance: -1)
  for scout in club.scouts.mitems:
    scout.skill = random.below(grades.b) + 1
    scout.personality = random.below(personalities)
  game.guessRecord(id)

func completeManager*(game: var Game; id: ManagerId; random: var Random) =
  ## The same for a manager.
  template manager: untyped = game.managers[id]
  if manager.yearsInGame notin 0 .. longestCareer: manager.yearsInGame = 0
  if manager.motivation notin 1 .. talents: manager.motivation = random.below(talents) + 1
  if manager.judgement notin 1 .. talents: manager.judgement = random.below(talents) + 1
  if manager.reputation notin 1 .. talents: manager.reputation = random.below(unknownFame) + 1
  let club = if manager.club.isSome: some(game.clubs[manager.club.get]) else: none(Club)
  manager.fillStyle(club)
  manager.personality = random.below(personalities)
  manager.lastClub = none(ClubId)
  manager.lastNationalTeam = none(ClubId)
  manager.grudges = 0

func settleTeam(game: var Game; id: ClubId; keepHabits: KeepHabits; random: var Random) =
  ## The eleven whom the club would choose have played together for long, at the same places. Then
  ## it chooses again without them, and those know each other a bit.
  let order = Order(club: id, side: homeSide, wish: play)
  for settled in settledTeams:
    game.clubs[id] = game.chooseTeam(Match(), order, random)
    for number in 1 .. lineupSize:
      let shirt = game.clubs[id].shirts[number]
      if shirt.wearer.isNone: continue
      game.players[shirt.wearer.get].settled = settled
      game.players[shirt.wearer.get].isUnavailable = true
      keepHabits(shirt.wearer.get, shirt.place)

func beginClub*(game: var Game; id: ClubId; table: Option[TablePlace]; keepHabits: KeepHabits;
                kept: set[Bug]; random: var Random) =
  ## Find out how good a team is and what it can pay, and let it train.
  template club: untyped = game.clubs[id]
  game.rateSquad(id)
  if club.isNational: club.bidInterval = game.countBidInterval(id, game.today.get)
  elif game.isReal(id):
    club.wageLimit = game.affordableWage(id, table, kept)
    game.settleTeam(id, keepHabits, random)
  elif game.minorTeam == some(id): club.wageLimit = minorTeamsWages
  club.takeFormation(usualFormation)
  club.emptyShirts
  club.currentStyle = usualStyle

func sortByName*(game: var Game) =
  ## List the clubs in the order of the alphabet.
  game.clubsByName.setLen(0)
  for id in game.clubs.ids: game.clubsByName.add id
  let names = collect(for club in game.clubs.items: club.englishShortName)
  game.clubsByName.sortBySwapping(proc (one, other: ClubId): bool =
    names[int(one)] < names[int(other)])
