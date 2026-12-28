## Who plays in the three cups for clubs of Europe.
##
## Where the leagues of a country are played, those who earned a place get it. Elsewhere it is one
## of the best clubs, but in the first season it is who was there in truth.

import std/[options, sequtils]
import ../sim/[european_cups, random, swap_sorting, teams]
import chosen_entrants, competition_office, cup_entrants, european_places

type Selection = object
  ## A cup that is being filled.
  cup: CompetitionId
  closed: seq[CompetitionId] ## Who is in one of these cannot enter; it is one of them.
  banned: Option[ClubId]
  hasLostHolder: bool ## The banned one was in it, so its country may send another club.

const
  cups = [championsLeague, cupWinnersCup, uefaCup] ## A club that is in one is in no later one.
  mostSeconds = 9 ## countries, of which all but the last send their second to the Champions League

proc startSelection(office: CompetitionOffice; cup: EuropeanCup): Selection =
  result.cup = office.game.famous[cup.plan.cup]
  for name in cups:
    result.closed.add office.game.famous[name]
    if name == cup.plan.cup: break
  let banned = bannedClubIn(office.game.today.get.year)
  if banned != "": result.banned = office.findTeamNamed(banned)

proc isTaken(office: CompetitionOffice; selection: Selection; club: ClubId): bool =
  selection.closed.anyIt(club in office.readEntrants(it))

proc isFree(office: CompetitionOffice; selection: Selection; club: ClubId): bool =
  not office.isTaken(selection, club) and some(club) != selection.banned

proc enter(office: CompetitionOffice; selection: Selection; club: ClubId; place: int) =
  ## Let a club take part, and note where it stands in the order of all entrants for now.
  office.addEntrant(selection.cup, club)
  office.storeExpectedPlace(club, selection.cup, place)

proc isInFirstSeason(office: CompetitionOffice): bool = office.game.season == firstGameSeason

proc choose(office: CompetitionOffice; selection: Selection; country: ClubId; luck: int;
            place = none(int)): Option[ClubId] =
  ## A club of a country whose leagues are not played. The last season is only known of the first.
  office.chooseEntrant(EntrantSearch(
    nation: country, luck: luck, banned: selection.banned,
    place: if office.isInFirstSeason: place else: none(int),
    taken: selection.closed.mapIt(office.readEntrants(it)).concat))

proc findPlayed(office: CompetitionOffice; nation: ClubId): Option[Country] =
  ## Whose leagues are those of a country? Wales has none here.
  for country, league in office.game.leagues:
    if league.isPlayed and league.nations[0] == nation: return some(country)
  none(Country)

proc listEuropean(office: CompetitionOffice): seq[ClubId] =
  result = @[]
  for id, club in office.game.clubs:
    if club.continent == some(europe): result.add id

proc enterChampions(office: CompetitionOffice; selection: Selection; country: Country) =
  ## The champions, and the second of a good country. In Belgium others come in for those who
  ## cannot.
  let nation = office.game.leagues[country].nations[0]
  let rank = office.places.readPlaces(nation).rank
  let sendsSecond = rank < mostSeconds and (country != belgium or office.game.seasonsBegun > 1)
  let ranking = office.orderClubs(country, topDivisions[country])
  var next = 0
  for place in [placeOfChampion(rank), placeOfSecond(rank)][0 .. ord(sendsSecond)]:
    if country == belgium:
      while not office.isFree(selection, ranking[next]): inc next
    if not office.isTaken(selection, ranking[next]): office.enter(selection, ranking[next], place)
    inc next

proc chooseChampions(office: CompetitionOffice; selection: Selection; nation: ClubId) =
  ## The same for a country whose leagues are not played.
  const (lastRank, luck) = (48, 1)
  let rank = office.places.readPlaces(nation).rank
  let isFirst = office.game.seasonsBegun == 1
  if rank <= lastRank:
    let club = office.choose(selection, nation, luck, place = some(1))
    if club.isSome: office.enter(selection, club.get, placeOfChampion(rank))
  office.refresh(nation)
  if rank < mostSeconds or isFirst and office.game.clubs[nation].englishShortName == turkey:
    let club = office.choose(selection, nation, luck, place = some(2))
    if club.isSome and not (isFirst and nation == office.game.leagues[belgium].nations[0]):
      office.enter(selection, club.get, placeOfSecond(rank))

proc enterCupWinners(office: CompetitionOffice; selection: Selection; country: Country) =
  ## Who won the cup of a country, or else who lost its final.
  let final = office.readLastFinal(office.game.famous[nationalCups[country]])
  for club in [final.winner, final.second]:
    if office.isFree(selection, club):
      office.addEntrant(selection.cup, club)
      return

proc chooseCupWinners(office: CompetitionOffice; selection: Selection; nation: ClubId) =
  const luck = 3
  if office.isInFirstSeason:
    for country, league in office.game.leagues:
      let known = office.findTeamNamed(cupWinnersOf1997[country])
      if league.nations[0] == nation and known.isSome and office.game.isReal(known.get):
        office.addEntrant(selection.cup, known.get)
        return
  let club = office.choose(selection, nation, luck)
  if club.isSome: office.addEntrant(selection.cup, club.get)

proc listNextBest(office: CompetitionOffice; country: Country): seq[ClubId] =
  ## Who gets a place in the UEFA Cup, as long as it is in no other cup.
  let ranking = office.orderClubs(country, topDivisions[country])
  result = ranking[1 .. ^1]
  let leagueCup = leagueCupFor(country, office.game.today.get.year)
  if leagueCup.isSome:
    result.insert(office.readLastFinal(office.game.famous[leagueCup.get]).winner, 1)

proc enterNextBest(office: CompetitionOffice; selection: Selection; nation: ClubId) =
  ## Fill the places of a country in the UEFA Cup.
  const luck = 1
  let share = office.places.readPlaces(nation)
  let played = office.findPlayed(nation)
  let hasLeagueCup = played.isNone and office.isInFirstSeason and
    nation == office.game.leagues[england].nations[0]
  for number in 1 .. share.places - ord(hasLeagueCup):
    let club =
      if played.isSome:
        some(office.listNextBest(played.get).filterIt(office.isFree(selection, it))[0])
      else: office.choose(selection, nation, luck,
                          place = some(number + 1 + ord(share.rank < mostSeconds)))
    if club.isSome: office.enter(selection, club.get, share.rank + 1)
  if not hasLeagueCup: return
  let winner = office.findTeamNamed(leagueCupWinnerOf1997)
  if winner.isSome: office.addEntrant(selection.cup, winner.get)

proc enterByRight(office: CompetitionOffice; selection: Selection; cup: EuropeanCup) =
  ## Let all in who have earned it, or may have.
  if cup.qualification == nextBest:
    for nation in office.listEuropean:
      if office.places.readPlaces(nation).places > 0: office.enterNextBest(selection, nation)
    return
  for country in drawnCountries:
    if not office.game.leagues[country].isPlayed: continue
    if cup.qualification == champions: office.enterChampions(selection, country)
    else: office.enterCupWinners(selection, country)
  for nation in office.listEuropean:
    if office.findPlayed(nation).isSome: continue
    if cup.qualification == champions: office.chooseChampions(selection, nation)
    else: office.chooseCupWinners(selection, nation)

proc dropBanned(office: CompetitionOffice; selection: var Selection; cup: EuropeanCup) =
  ## Put the last entrant in the place of a banned one that has got in as the holder. The original
  ## put it in the place of the next one instead. So the banned one took part in two of the cups,
  ## while for the Champions League it tried again and again, and the game never went on.
  var teams = office.readEntrants(selection.cup)
  let place = if selection.banned.isSome: teams.find(selection.banned.get) else: -1
  if place < 0: return
  let isNextOne = office.letsBannedHolderPlay and cup.qualification != champions
  teams[place + ord(isNextOne)] = teams[^1]
  office.replaceEntrants(selection.cup, teams[0 .. ^2])
  selection.hasLostHolder = true

func canFill(game: Game; cup: EuropeanCup; nation: ClubId; club: Option[ClubId]): bool =
  ## May a club take one of the places that are left?
  club.isSome and (cup.qualification != champions or
    game.isReal(club.get) and not game.isNational(club.get) and
    not game.clubs[club.get].isReserveTeam and not game.isPlayed(club.get))

proc fillWithOthers(office: CompetitionOffice; selection: Selection; cup: EuropeanCup) =
  ## Choose clubs of any country whose leagues are not played until there are enough.
  let luck = if cup.qualification == cupWinners: 3 else: 1
  while office.readEntrants(selection.cup).len < cup.plan.teams:
    var random = office.readRandom
    let nation = ClubId(random.below(office.game.clubs.len))
    office.storeRandom(random)
    if office.game.clubs[nation].continent != some(europe): continue
    case cup.qualification
    of champions: discard
    of cupWinners:
      if office.findPlayed(nation).isSome and
          not (selection.hasLostHolder and nation == office.game.leagues[belgium].nations[0]):
        continue
    of nextBest:
      if office.game.isPlayed(nation): continue
    let club = office.choose(selection, nation, luck,
                             place = if cup.qualification == champions: some(1) else: none(int))
    if office.game.canFill(cup, nation, club):
      if cup.qualification == cupWinners: office.addEntrant(selection.cup, club.get)
      else: office.enter(selection, club.get, cup.placeOfOthers)

proc orderByCountry(office: CompetitionOffice; selection: Selection) =
  ## Put those first who came in as the best of a good country.
  var teams = office.readEntrants(selection.cup)
  func isBefore(one, other: ClubId): bool =
    {.cast(noSideEffect).}:
      office.readExpectedPlace(one, selection.cup) < office.readExpectedPlace(other, selection.cup)
  teams.sortBySwapping(isBefore)
  office.replaceEntrants(selection.cup, teams)

proc selectHolder*(office: CompetitionOffice; cup: EuropeanCup) =
  ## The first who may enter is the one who won the cup the last time.
  let selection = office.startSelection(cup)
  let holder = office.readLastFinal(selection.cup).winner
  if not office.isTaken(selection, holder): office.enter(selection, holder, 1)

proc selectOthers*(office: CompetitionOffice; cup: EuropeanCup) =
  ## Find everybody else.
  var selection = office.startSelection(cup)
  office.refreshClubs
  office.enterByRight(selection, cup)
  if cup.qualification == champions: office.fillWithOthers(selection, cup)
  office.dropBanned(selection, cup)
  office.fillWithOthers(selection, cup)
  if cup.qualification != cupWinners: office.orderByCountry(selection)
