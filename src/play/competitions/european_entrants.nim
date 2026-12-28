## Who plays in the three cups for clubs of Europe.
##
## Where the leagues of a country are played, those who earned a place get it. Elsewhere it is one
## of the best clubs, but in the first season it is who was there in truth.

import std/[options, sequtils]
import ../../sim/[random, swap_sorting, teams]
import ../../sim/competitions/european_cups
import chosen_entrants, cup_entrants, european_places, organizer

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

proc isInFirstSeason(organizer: Organizer): bool = organizer.game.season == firstGameSeason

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
  if organizer.isInFirstSeason:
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
  let hasLeagueCup = played.isNone and organizer.isInFirstSeason and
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

proc fillWithOthers(organizer: Organizer; selection: Selection; cup: EuropeanCup) =
  ## Choose clubs of any country whose leagues are not played until there are enough.
  let luck = if cup.qualification == cupWinners: 3 else: 1
  while organizer.entrantsOf(selection.cup).len < cup.plan.teams:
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
    if organizer.game.canFill(cup, nation, club):
      if cup.qualification == cupWinners: organizer.addEntrant(selection.cup, club.get)
      else: organizer.enter(selection, club.get, cup.placeOfOthers)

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
