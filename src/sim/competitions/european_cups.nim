## The cups for clubs of Europe, and how many places in them each country gets.

import std/options
import ../[games, lists, random, teams]
import competition_ranks, cup_plans

export competition_ranks, cup_plans

# --- European cups ---
# The cups for clubs of Europe: when they are played, how they are drawn, and who may take part.

type
  Qualification* = enum
    ## Who of a country comes into a cup.
    champions ## and the second of a good country
    cupWinners ## or who lost the final
    nextBest ## who is in none of the others
  EuropeanCup* = object
    plan*: CupPlan
    qualification*: Qualification
    busyRounds*: Slice[int] ## on whose days no league plays
    leastSeats*: int ## of the ground of the final

func seat(group, line: int): GroupSeat = GroupSeat(group: group, line: line)

func twoLegs(stage: RoundStage; first, second: SeasonDay; number: int): seq[PlannedRound] =
  ## Two rounds from this number on, each of which has to be over before the next one.
  @[planned(stage, first.day, first.month, noDecider, number + 1, firstLeg),
    planned(stage, second.day, second.month, awayGoalsAndExtraTime, number + 2, secondLeg)]

func finalOn(day, month: int): PlannedRound =
  planned(final, day, month, extraTimeAndPenalties, 0, singleMatch, onFixedGround)

const
  bannedClub = "Anderlecht"
  bannedIn = 1998
  drawnCountries* = [england, scotland, italy, germany, france, spain, netherlands, belgium,
                     portugal] ## in the order in which their clubs are looked for
  leagueCupUntil = 1999 ## The winner of England's plays in Europe.
  firstGameSeason* = 1997
  turkey* = "Turkey"
  cupWinnersOf1997* = [
    england: "Chelsea", scotland: "Kilmarnock", germany: "Stuttgart", france: "Nice",
    italy: "Vicenza", spain: "Betis", netherlands: "Roda", belgium: "Germinal Ekeren",
    portugal: "Boavista"]
  leagueCupWinnerOf1997* = "Leicester"
  japan* = "Japan"
  southAmericans* = ["Brazil", "Argentina", "Uruguay"]

  championsLeaguePlan* = EuropeanCup(
    qualification: champions, busyRounds: 4 .. 14, leastSeats: 60000,
    plan: CupPlan(
      cup: championsLeague, teams: 56, isQuiet: true, singleRounds: never, lastRound: 14,
      entries: @[Entry(round: 0, teams: 24 .. 55), Entry(round: 2, teams: 8 .. 23),
                 Entry(round: 4, teams: 0 .. 7)],
      groups: some(GroupPlan(size: 4, matches: 6, through: 2, seconds: bestGoOn, secondsCounted: 2,
                             firstRound: 4, draw: seedsApart)),
      firstKnockout: 10,
      knockoutOrder: @[seat(0, 0), seat(1, 1), seat(2, 0), seat(3, 1), seat(4, 0), seat(5, 1),
                       seat(3, 0), seat(2, 1), seat(1, 0), seat(0, 1), seat(5, 0), seat(4, 1)],
      rounds: twoLegs(preliminaryRound, on(23, 7), on(30, 7), 0) &
        twoLegs(firstRound, on(13, 8), on(27, 8), 2) &
        plannedGroups([on(17, 9), on(1, 10), on(22, 10), on(5, 11), on(26, 11), on(10, 12)],
                      limit = 10) &
        twoLegs(quarterFinal, on(3, 3), on(17, 3), 10) &
        twoLegs(semiFinal, on(31, 3), on(14, 4), 12) & @[finalOn(19, 5)]))

  cupWinnersCupPlan* = EuropeanCup(
    qualification: cupWinners, busyRounds: 2 .. 10, leastSeats: 40000,
    plan: CupPlan(
      cup: cupWinnersCup, teams: 48, isQuiet: true, singleRounds: never, lastRound: 10,
      entries: @[Entry(round: 0, teams: 16 .. 47), Entry(round: 2, teams: 0 .. 15)],
      drawRule: seededLate, seededFrom: 2,
      rounds: twoLegs(preliminaryRound, on(14, 8), on(28, 8), 0) &
        twoLegs(firstRound, on(18, 9), on(2, 10), 2) &
        twoLegs(secondRound, on(23, 10), on(6, 11), 4) &
        twoLegs(quarterFinal, on(4, 3), on(18, 3), 6) &
        twoLegs(semiFinal, on(1, 4), on(15, 4), 8) & @[finalOn(12, 5)]))

  uefaCupPlan* = EuropeanCup(
    qualification: nextBest, busyRounds: 4 .. 14, leastSeats: 50000,
    plan: CupPlan(
      cup: uefaCup, teams: 86, isQuiet: true, singleRounds: never, lastRound: 14,
      entries: @[Entry(round: 0, teams: 50 .. 85), Entry(round: 2, teams: 28 .. 49),
                 Entry(round: 4, teams: 0 .. 27), Entry(round: 4, teams: 86 .. 101)],
      lateRound: some(2), drawRule: seededLate, seededFrom: 4,
      rounds: twoLegs(preliminaryRound, on(23, 7), on(30, 7), 0) &
        twoLegs(firstRound, on(12, 8), on(26, 8), 2) &
        twoLegs(secondRound, on(16, 9), on(30, 9), 4) &
        twoLegs(thirdRound, on(21, 10), on(4, 11), 6) &
        twoLegs(fourthRound, on(25, 11), on(9, 12), 8) &
        twoLegs(quarterFinal, on(2, 3), on(16, 3), 10) &
        twoLegs(semiFinal, on(30, 3), on(13, 4), 12) & @[finalOn(5, 5)]))

  worldClubRounds* = @[finalOn(1, 12)]
  europeanSuperRounds* = @[planned(final, 6, 1, noDecider, 1, firstLeg),
                           planned(final, 27, 1, awayGoalsAndExtraTime, 0, secondLeg)]

func placeOfChampion*(rank: int): int =
  ## Where the champion of a country is among all entrants, by the rank of the country. The seconds
  ## of the best countries come after those of the first sixteen.
  const (lastBefore, seconds) = (16, 8)
  if rank <= lastBefore: rank + 1 else: rank + seconds + 1

func placeOfSecond*(rank: int): int =
  const lastBefore = 16
  rank + lastBefore + 1

func placeOfOthers*(cup: EuropeanCup): int =
  ## The place of those who only fill the cup up.
  case cup.qualification
  of champions: 56
  of cupWinners: 0
  of nextBest: 22

func leagueCupFor*(country: Country; year: int): Option[FamousCompetition] =
  ## The second cup of a country, if it leads to Europe.
  case country
  of england: (if year <= leagueCupUntil: some(englishLeagueCup) else: none(FamousCompetition))
  of scotland: some(scottishLeagueCup)
  of germany, france, italy, spain, netherlands, belgium, portugal: none(FamousCompetition)

func bannedClubIn*(year: int): string = (if year == bannedIn: bannedClub else: "")
  ## Who may not play in Europe that year in the original. The ban was lifted in truth, after the
  ## original had come out.


func isFromSamePlace(one, other: Club): bool =
  ## Are they clubs of the same country, or countries of the same continent?
  one.nation == other.nation and one.continent == other.continent

func canHostFinal(game: Game; id: ClubId; taken: openArray[ClubId]; leastSeats: int): bool =
  ## Is it a good ground in a good country of Europe that no other final goes to? A national team
  ## has a ground too.
  const goodEnough = 1
  template team: untyped = game.clubs[id]
  if team.capacity < leastSeats or team.developed > goodEnough or not game.isReal(id): return false
  for other in taken:
    if team.isFromSamePlace(game.clubs[other]): return false
  if team.continent.isSome: return team.continent.get == europe
  template nation: untyped = game.clubs[team.nation.get]
  nation.developed <= goodEnough and nation.continent == some(europe)

func findLargestGround(game: Game; taken: openArray[ClubId]): int =
  ## How many places the largest ground has that a final could go to.
  result = 0
  for id, team in game.clubs:
    if game.canHostFinal(id, taken, result): result = team.capacity

func chooseHost*(game: Game; taken: openArray[ClubId]; leastSeats: int;
                 random: var Random): ClubId =
  ## Choose where a final is: not in a country with one of the grounds that are taken. If no ground
  ## is large enough, it is the largest one, or one of the largest.
  let largest = game.findLargestGround(taken)
  if largest == 0:
    raise newException(ValueError, "The database has no ground for a European final: one in a " &
      "well developed country of Europe where no other final is.")
  while true:
    result = ClubId(random.below(game.clubs.len))
    if game.canHostFinal(result, taken, min(leastSeats, largest)): return

# --- European places ---
# How many clubs of each country of Europe may play in the UEFA Cup.
#
# The countries go in the order of the points that their clubs have won in five years. Three more
# places are for countries whose clubs play fair.

type EuropeanCountry* = object
  country*: ClubId
  points*: int ## thousandths, of the last five years
  places*: int
  rank*: int ## from 1

const
  mostCountries = 48 ## that may send anybody
  fairPlayPlaces = 3
  placesUpTo = [(3, 4), (8, 3), (21, 2)] ## the last rank with so many places; all others have one
  fairestIn97 = ["England", "Norway", "Sweden"] ## as it was in the real seasons
  fairestIn98 = ["England", "Norway", "Finland"]

func placesOfRank(rank: int): int =
  for (last, places) in placesUpTo:
    if rank <= last: return places
  1

func rankCountries*(countries: openArray[EuropeanCountry]): seq[EuropeanCountry] =
  ## The best country first, with the places that its clubs have earned. The weakest ones
  ## get none.
  result = @countries
  result.sortBySwapping(proc (one, other: EuropeanCountry): bool = one.points > other.points)
  if result.len > mostCountries: result.setLen(mostCountries)
  for i, country in result.mpairs:
    country.rank = i + 1
    country.places = placesOfRank(country.rank)

func oddsOfFairPlay(region: int): int =
  ## In how many years a country of a part of Europe is among the fairest once.
  case region
  of 3, 15: 5 # Britain and the Alps
  of 9, 18, 19: 50 # Germany and the north
  else: 16

func winsFairPlay*(game: Game; country: EuropeanCountry; given: int; random: var Random): bool =
  ## Does the country get one more place, if so many were given before? The last countries get what
  ## is left.
  const firstByChance = 1999
  if given == fairPlayPlaces: return false
  template team: untyped = game.clubs[country.country]
  let year = game.today.get.year
  case year
  of 1997: team.englishShortName in fairestIn97
  of 1998: team.englishShortName in fairestIn98
  elif year >= firstByChance:
    random.isOneIn(team.region.oddsOfFairPlay) or
      country.rank + fairPlayPlaces - given > mostCountries
  else: false

# --- European records ---
# How well clubs and countries have done against those of other countries, which decides who is
# seeded.

const
  yearsOfClubs = 5
  yearsOfCountries = 3

type
  YearAbroad* = object
    points*, matches*: int
  EuropeanRecord* = array[1 .. yearsOfClubs, YearAbroad] ## the last year first
  RecordSum = object
    thousandths, matches: int

func add(sum: var RecordSum; year: YearAbroad) =
  const thousand = 1000
  sum.thousandths += year.points * thousand
  sum.matches += year.matches

func average(sum: RecordSum): int = (if sum.matches == 0: 0 else: sum.thousandths div sum.matches)
  ## Thousandths of a point for each match.

func rateCountry*(record: EuropeanRecord; standing: int): int =
  ## How good a national team is. If it has not played much, its players count too.
  const enough = 30
  var sum: RecordSum
  for year in 1 .. yearsOfCountries: sum.add record[year]
  if sum.matches >= enough: return sum.average
  ((enough - sum.matches) * standing * 10 + sum.average * sum.matches) div enough

func rateClub*(own: EuropeanRecord; ofCountry: openArray[EuropeanRecord];
               yearsPlayed, standing: int): int =
  ## How good a club is: as good as all of its country, or better. For the years before the game
  ## its `standing` has to do.
  const (matchesBefore, worth) = (10, 100)
  var mine, ours: RecordSum
  for record in ofCountry:
    for year in 1 .. yearsOfClubs:
      if year <= yearsPlayed: ours.add record[year]
      else:
        ours.matches += matchesBefore
        ours.thousandths += standing * worth
  for year in 1 .. min(yearsPlayed, yearsOfClubs): mine.add own[year]
  max(ours.average, mine.average)

# --- European points ---
# How good the clubs of each country were in the cups of Europe in the last years. That decides how
# many of them may take part.

const yearsCounted* = 6 ## the season that is over, and those before

type
  EuropeanSeason* = object
    ## What a club has done there in a season.
    matches*: int ## 0 if it did not take part
    points*: int
  History*[T] = array[yearsCounted, T] ## the latest season first

func rateCountry*(seasons: openArray[EuropeanSeason]): int =
  ## A thousand times the points that its clubs got on average, without those who stayed at home.
  var count = 0
  result = 0
  for season in seasons:
    if season.matches != 0:
      result += season.points
      inc count
  if count > 0: result = result * 1000 div count

func rateCountries*(game: Game; latest: List[ClubId, EuropeanSeason]):
    seq[tuple[country: ClubId; rating: int]] =
  ## The same for each country of Europe, by the season of every club.
  result = @[]
  for country in game.clubs.ids:
    if not game.isNational(country) or game.clubs[country].continent != some(europe): continue
    var seasons: seq[EuropeanSeason]
    for club, season in latest:
      if not game.isNational(club) and game.clubs[club].nation == some(country):
        seasons.add season
    result.add (country, seasons.rateCountry)

func followedBy*[T](history: History[T]; latest: T): History[T] =
  ## The same with one season more. The oldest is forgotten.
  result[0] = latest
  for year in 1 ..< yearsCounted: result[year] = history[year - 1]
