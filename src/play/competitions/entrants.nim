## Who takes part in the cups: those of a country, and those of Europe.

import std/[algorithm, options, sequtils]
import ../../sim/[lists, random, teams]
import ../../sim/competitions/[competition_ranks, cup_draws, cup_plans, european_cups]
import ../../sim/start/entries
import european_places, league_season, organizer

# --- Cup entrants ---
# Who takes part in a domestic cup, in the order in which they enter it.

proc orderClubs*(organizer: Organizer; country: Country;
                 name: FamousCompetition): seq[ClubId] =
  ## The clubs of a division in the order of the last season.
  let division = organizer.game.famous[name]
  organizer.game.orderByLastSeason(organizer.findClubs(country, division), division)

proc listTeamsInEurope(organizer: Organizer): seq[ClubId] =
  ## All who take part in a European cup.
  result = @[]
  for name in [championsLeague, cupWinnersCup, uefaCup]:
    result.add organizer.entrantsOf(organizer.game.famous[name])

proc findClubsInEurope*(organizer: Organizer; country: Country): seq[ClubId] =
  ## Who also plays in one of the European cups.
  let nation = organizer.game.leagues[country].nations[0]
  let european = organizer.listTeamsInEurope
  result = @[]
  for id, club in organizer.game.clubs:
    if club.nation == some(nation) and not club.isUnder21 and id in european: result.add id

proc findRegionalEntrants(organizer: Organizer; plan: CupPlan): seq[ClubId] =
  ## The clubs of the lower divisions that do not play in Europe, and the last ones of the division
  ## above them until there are enough.
  let nation = organizer.game.leagues[plan.country].nations[0]
  let inEurope = organizer.listTeamsInEurope
  let lower = plan.divisions[0 .. ^2].mapIt(some(organizer.game.famous[it]))
  result = @[]
  for id, club in organizer.game.clubs:
    if club.nation == some(nation) and club.division in lower and id notin inEurope: result.add id
  for club in organizer.orderClubs(plan.country, plan.divisions[^1]).reversed:
    if result.len >= plan.teams: break
    if club notin inEurope and club notin result: result.add club

proc findEntrants*(organizer: Organizer; plan: CupPlan): seq[ClubId] =
  ## The clubs of the divisions that take part.
  if plan.drawRule == regional: return organizer.findRegionalEntrants(plan)
  if plan.drawRule == withSeeds:
    result = organizer.findClubsInEurope(plan.country)
  for name in plan.holders:
    let winner = organizer.lastFinalOf(organizer.game.famous[name]).winner
    if winner notin result: result.add winner
  for division in plan.divisions:
    for club in organizer.orderClubs(plan.country, division):
      if club notin result: result.add club
  result.setLen(min(result.len, plan.teams))

proc orderEntrants*(organizer: Organizer; plan: CupPlan; teams: seq[ClubId]): seq[ClubId] =
  ## The order in which they enter: by division if some are seeds, or by where in the country they
  ## are.
  result = teams
  case plan.drawRule
  of withSeeds: result.sortByWorth(teams.mapIt(-organizer.game.findTier(it)))
  of regional: result.sortByWorth(teams.mapIt(organizer.game.clubs[it].y))
  of byChance, lowerAtHome, asPlanned, seededLate: discard

proc fillUp*(organizer: Organizer; plan: CupPlan; cup: CompetitionId; entered: int) =
  ## Let clubs from below the divisions take part too.
  const extraLuck = 2
  let nation = organizer.game.leagues[plan.country].nations[0]
  let below = organizer.game.competitions[organizer.game.famous[plan.divisions[^1]]].divisionBelow
  for _ in entered ..< plan.teams:
    organizer.addEntrant(cup, organizer.chooseFromBelow(nation, below, cup, extraLuck))

# --- European entrants ---
# Who plays in the three cups for clubs of Europe.
#
# Where the leagues of a country are played, those who earned a place get it. Elsewhere it is one
# of the best clubs, but in the first season it is who was there in truth.

type Selection = object
  ## A cup that is being filled.
  cup: CompetitionId
  closed: seq[CompetitionId] ## Who is in one of these cannot enter; it is one of them.
  banned: Option[ClubId]
  hasLostHolder: bool ## The banned one was in it, so its country may send another club.

const
  cups = [championsLeague, cupWinnersCup, uefaCup] ## A club that is in one is in no later one.
  mostSeconds = 9 ## countries, of which all but the last send their second to the Champions League

proc findBanned*(organizer: Organizer): Option[ClubId] =
  ## The club that may not play in Europe this year, if the original's ban is kept.
  let banned = bannedClubIn(organizer.game.today.get.year)
  if anderlechtBan notin organizer.kept or banned == "": none(ClubId)
  else: organizer.findTeamNamed(banned)

proc startSelection(organizer: Organizer; cup: EuropeanCup): Selection =
  result.cup = organizer.game.famous[cup.plan.cup]
  for name in cups:
    result.closed.add organizer.game.famous[name]
    if name == cup.plan.cup: break
  result.banned = organizer.findBanned

proc isTaken(organizer: Organizer; selection: Selection; club: ClubId): bool =
  selection.closed.anyIt(club in organizer.entrantsOf(it))

proc isFree(organizer: Organizer; selection: Selection; club: ClubId): bool =
  not organizer.isTaken(selection, club) and some(club) != selection.banned

proc enter(organizer: Organizer; selection: Selection; club: ClubId; place: int) =
  ## Let a club take part, and note where it stands in the order of all entrants for now.
  organizer.addEntrant(selection.cup, club)
  organizer.expectedPlaceOf(club, selection.cup) = place

proc isInFirstSeason(organizer: Organizer): bool = 
  organizer.game.season == organizer.game.firstSeason

proc isIn1997(organizer: Organizer): bool =
  ## Then it is known who had won the cups in truth, unless the game began before.
  organizer.isInFirstSeason and organizer.game.season == usualSeason.first

proc choose(organizer: Organizer; selection: Selection; country: ClubId; luck: int;
            place = none(int)): Option[ClubId] =
  ## A club of a country whose leagues are not played. The last season is only known of the first.
  organizer.chooseEntrant(EntrantSearch(
    nation: country, luck: luck, banned: selection.banned,
    place: if organizer.isInFirstSeason: place else: none(int),
    taken: selection.closed.mapIt(organizer.entrantsOf(it)).concat))

proc findPlayed(organizer: Organizer; nation: ClubId): Option[Country] =
  ## Whose leagues are those of a country? Wales has none here.
  for country, league in organizer.game.leagues:
    if league.isPlayed and league.nations[0] == nation: return some(country)
  none(Country)

proc listEuropean(organizer: Organizer): seq[ClubId] =
  result = @[]
  for id, club in organizer.game.clubs:
    if club.continent == some(europe): result.add id

proc enterChampions(organizer: Organizer; selection: Selection; country: Country) =
  ## The champions, and the second of a good country. In Belgium others come in for those who
  ## cannot.
  let nation = organizer.game.leagues[country].nations[0]
  let rank = organizer.world.readPlaces(nation).rank
  let sendsSecond = rank < mostSeconds and (country != belgium or organizer.game.seasonsBegun > 1)
  let ranking = organizer.orderClubs(country, topDivisions[country])
  var next = 0
  for place in [placeOfChampion(rank), placeOfSecond(rank)][0 .. ord(sendsSecond)]:
    if country == belgium:
      while not organizer.isFree(selection, ranking[next]): inc next
    if not organizer.isTaken(selection, ranking[next]):
      organizer.enter(selection, ranking[next], place)
    inc next

proc chooseChampions(organizer: Organizer; selection: Selection; nation: ClubId) =
  ## The same for a country whose leagues are not played.
  const (lastRank, luck) = (48, 1)
  let rank = organizer.world.readPlaces(nation).rank
  let isFirst = organizer.game.seasonsBegun == 1
  if rank <= lastRank:
    let club = organizer.choose(selection, nation, luck, place = some(1))
    if club.isSome: organizer.enter(selection, club.get, placeOfChampion(rank))
  if rank < mostSeconds or isFirst and organizer.game.clubs[nation].englishShortName == turkey:
    let club = organizer.choose(selection, nation, luck, place = some(2))
    if club.isSome and not (isFirst and nation == organizer.game.leagues[belgium].nations[0]):
      organizer.enter(selection, club.get, placeOfSecond(rank))

proc enterCupWinners(organizer: Organizer; selection: Selection; country: Country) =
  ## Who won the cup of a country, or else who lost its final.
  let final = organizer.lastFinalOf(organizer.game.famous[nationalCups[country]])
  for club in [final.winner, final.second]:
    if organizer.isFree(selection, club):
      organizer.addEntrant(selection.cup, club)
      return

proc chooseCupWinners(organizer: Organizer; selection: Selection; nation: ClubId) =
  const luck = 3
  if organizer.isIn1997:
    for country, league in organizer.game.leagues:
      let known = organizer.findTeamNamed(cupWinnersOf1997[country])
      if league.nations[0] == nation and known.isSome and organizer.game.isReal(known.get):
        organizer.addEntrant(selection.cup, known.get)
        return
  let club = organizer.choose(selection, nation, luck)
  if club.isSome: organizer.addEntrant(selection.cup, club.get)

proc listNextBest(organizer: Organizer; country: Country): seq[ClubId] =
  ## Who gets a place in the UEFA Cup, as long as it is in no other cup.
  let ranking = organizer.orderClubs(country, topDivisions[country])
  result = ranking[1 .. ^1]
  let leagueCup = leagueCupFor(country, organizer.game.today.get.year)
  if leagueCup.isSome:
    result.insert(organizer.lastFinalOf(organizer.game.famous[leagueCup.get]).winner, 1)

proc enterNextBest(organizer: Organizer; selection: Selection; nation: ClubId) =
  ## Fill the places of a country in the UEFA Cup.
  const luck = 1
  let share = organizer.world.readPlaces(nation)
  let played = organizer.findPlayed(nation)
  let hasLeagueCup = played.isNone and organizer.isIn1997 and
    nation == organizer.game.leagues[england].nations[0]
  for number in 1 .. share.places - ord(hasLeagueCup):
    let club =
      if played.isSome:
        some(organizer.listNextBest(played.get).filterIt(organizer.isFree(selection, it))[0])
      else: organizer.choose(selection, nation, luck,
                             place = some(number + 1 + ord(share.rank < mostSeconds)))
    if club.isSome: organizer.enter(selection, club.get, share.rank + 1)
  if not hasLeagueCup: return
  let winner = organizer.findTeamNamed(leagueCupWinnerOf1997)
  if winner.isSome: organizer.addEntrant(selection.cup, winner.get)

proc enterByRight(organizer: Organizer; selection: Selection; cup: EuropeanCup) =
  ## Let all in who have earned it, or may have.
  if cup.qualification == nextBest:
    for nation in organizer.listEuropean:
      if organizer.world.readPlaces(nation).places > 0: organizer.enterNextBest(selection, nation)
    return
  for country in drawnCountries:
    if not organizer.game.leagues[country].isPlayed: continue
    if cup.qualification == champions: organizer.enterChampions(selection, country)
    else: organizer.enterCupWinners(selection, country)
  for nation in organizer.listEuropean:
    if organizer.findPlayed(nation).isSome: continue
    if cup.qualification == champions: organizer.chooseChampions(selection, nation)
    else: organizer.chooseCupWinners(selection, nation)

proc dropBanned(organizer: Organizer; selection: var Selection; cup: EuropeanCup) =
  ## Put the last entrant in the place of a banned one that has got in as the holder. The original
  ## put it in the place of the next one instead. So the banned one took part in two of the cups,
  ## while for the Champions League it tried again and again, and the game never went on.
  var teams = organizer.entrantsOf(selection.cup)
  let place = if selection.banned.isSome: teams.find(selection.banned.get) else: -1
  if place < 0: return
  let isNextOne = organizer.letsBannedHolderPlay and cup.qualification != champions
  teams[place + ord(isNextOne)] = teams[^1]
  organizer.replaceEntrants(selection.cup, teams[0 .. ^2])
  selection.hasLostHolder = true

func canFill(game: Game; cup: EuropeanCup; nation: ClubId; club: Option[ClubId]): bool =
  ## May a club take one of the places that are left?
  club.isSome and (cup.qualification != champions or
    game.isReal(club.get) and not game.isNational(club.get) and
    not game.clubs[club.get].isReserveTeam and not game.isPlayed(club.get))

proc enterLate(organizer: Organizer; selection: Selection; cup: EuropeanCup; club: ClubId) =
  ## Give a club one of the places that are left.
  if cup.qualification == cupWinners: organizer.addEntrant(selection.cup, club)
  else: organizer.enter(selection, club, cup.placeOfOthers)

proc fillWithAny(organizer: Organizer; selection: Selection; cup: EuropeanCup) =
  ## Let the best clubs of Europe in that are left, also from countries whose leagues are played.
  template game: untyped = organizer.game
  var clubs: seq[ClubId]
  for id, club in game.clubs:
    if game.isReal(id) and not club.isReserveTeam and club.nation.isSome and
        game.clubs[club.nation.get].continent == some(europe) and organizer.isFree(selection, id):
      clubs.add id
  clubs.sortByWorth(clubs.mapIt(game.clubs[it].reputation))
  let count = cup.plan.teams - organizer.entrantsOf(selection.cup).len
  if clubs.len < count: raise newException(ValueError, "there are too few clubs in Europe")
  for club in clubs[0 ..< count]: organizer.enterLate(selection, cup, club)

proc fillWithOthers(organizer: Organizer; selection: Selection; cup: EuropeanCup) =
  ## Choose clubs of any country whose leagues are not played until there are enough. If a database
  ## has too few of them, others get in.
  const patience = 100_000 ## so many tries altogether; the original's database needs a few hundred
  let luck = if cup.qualification == cupWinners: 3 else: 1
  var tries = 0
  while organizer.entrantsOf(selection.cup).len < cup.plan.teams:
    inc tries
    if tries > patience:
      organizer.fillWithAny(selection, cup)
      return
    let nation = ClubId(organizer.random.below(organizer.game.clubs.len))
    if organizer.game.clubs[nation].continent != some(europe): continue
    case cup.qualification
    of champions: discard
    of cupWinners:
      if organizer.findPlayed(nation).isSome and
          not (selection.hasLostHolder and nation == organizer.game.leagues[belgium].nations[0]):
        continue
    of nextBest:
      if organizer.game.isPlayed(nation): continue
    let club = organizer.choose(selection, nation, luck,
                                place = if cup.qualification == champions: some(1) else: none(int))
    if organizer.game.canFill(cup, nation, club): organizer.enterLate(selection, cup, club.get)

proc orderByCountry(organizer: Organizer; selection: Selection) =
  ## Put those first who came in as the best of a good country.
  var teams = organizer.entrantsOf(selection.cup)
  func isBefore(one, other: ClubId): bool =
    organizer.expectedPlaceOf(one, selection.cup) < organizer.expectedPlaceOf(other, selection.cup)
  teams.sortBySwapping(isBefore)
  organizer.replaceEntrants(selection.cup, teams)

proc selectHolder*(organizer: Organizer; cup: EuropeanCup) =
  ## The first who may enter is the one who won the cup the last time.
  let selection = organizer.startSelection(cup)
  let holder = organizer.lastFinalOf(selection.cup).winner
  if not organizer.isTaken(selection, holder): organizer.enter(selection, holder, 1)

proc selectOthers*(organizer: Organizer; cup: EuropeanCup) =
  ## Find everybody else.
  var selection = organizer.startSelection(cup)
  organizer.enterByRight(selection, cup)
  if cup.qualification == champions: organizer.fillWithOthers(selection, cup)
  organizer.dropBanned(selection, cup)
  organizer.fillWithOthers(selection, cup)
  if cup.qualification != cupWinners: organizer.orderByCountry(selection)
