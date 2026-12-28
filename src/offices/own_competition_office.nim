## The competitions straight from the world: their tables, their draws and who takes part in them.

import ../mode/[competition_office, fixture_office]
import ../sim/[competition_ranks, cup_draws, grounds, market, wage_limits]
import ../ui/[display, page]
import ../world/[bookkeeping, jobs, news, record_books, worlds]
import doors, own_fixture_office, own_place_office

type OwnCompetitionOffice = ref object of CompetitionOffice
  world: World
  display: Display
  doors: Doors
  clubNames, countryNames: Option[NameIndex] ## made when somebody is looked for, as that takes long

const
  mostFinals = 20 ## in the history of a competition
  mostLosers = 2 ## that a cup remembers
  tournaments = {worldCup, europeanChampionship} ## with a match for the third place
  nobody = ClubId(-1)

proc newCompetitionOffice*(world: World; display: Display; doors: Doors): CompetitionOffice =
  OwnCompetitionOffice(world: world, display: display, doors: doors,
                       fixtures: world.newFixtureOffice(display, doors),
                       places: world.newPlaceOffice)

template campaign(office: OwnCompetitionOffice; competition: CompetitionId): Campaign =
  office.world.campaigns[competition]

# The game is the world's own, so nothing about it can be out of date, and whoever changes it has
# changed it for all.

method begin(office: OwnCompetitionOffice) = discard

method game(office: OwnCompetitionOffice): var Game = office.world.game

method readGame(office: OwnCompetitionOffice): Game = office.world.game

method refresh(office: OwnCompetitionOffice; team: ClubId) = discard

method refreshClubs(office: OwnCompetitionOffice) = discard

method refreshGround(office: OwnCompetitionOffice; team: ClubId) = discard

method storeCompetition(office: OwnCompetitionOffice; competition: CompetitionId) = discard

method store(office: OwnCompetitionOffice; team: ClubId) = discard

method readRandom(office: OwnCompetitionOffice): Random = office.world.random

method storeRandom(office: OwnCompetitionOffice; random: Random) = office.world.random = random

# Tables

method printTable(office: OwnCompetitionOffice; competition: CompetitionId; group: int) =
  discard # there is no printer

method readTable(office: OwnCompetitionOffice; competition: CompetitionId; group = 0): LeagueTable =
  office.campaign(competition).tables[group]

method storeTable(office: OwnCompetitionOffice; competition: CompetitionId; group: int;
                  table: LeagueTable) =
  ## Who made the table need not know the points for a win, which are a rule of the competition.
  template kept: untyped = office.campaign(competition).tables[group]
  kept = table
  kept.pointsPerWin = office.world.game.competitions[competition].pointsPerWin

method storeFate(office: OwnCompetitionOffice; spot: Spot; fate: Fate) =
  office.campaign(spot.competition).tables[spot.group].lines[spot.line].fate = fate

method readExpectedPlace(office: OwnCompetitionOffice; team: ClubId;
                         competition: CompetitionId): int =
  office.world.clubAnnals[team].expectedPlaces[int(competition)]

method storeExpectedPlace(office: OwnCompetitionOffice; team: ClubId; competition: CompetitionId;
                          place: int) =
  office.world.clubAnnals[team].expectedPlaces[int(competition)] = place

method findStanding(office: OwnCompetitionOffice; team: ClubId): int =
  office.world.game.findPull(team)

# Who takes part, and the draws

proc noteTeamsLeft(office: OwnCompetitionOffice; competition: CompetitionId) =
  ## The rules find it in the game. So this follows on each change of who takes part or is drawn.
  office.world.game.competitions[competition].teamsLeft =
    office.campaign(competition).countTeamsLeft

method endDraws(office: OwnCompetitionOffice; cup: CompetitionId) =
  office.campaign(cup).draw.setLen(0)
  office.noteTeamsLeft(cup)

method startSeason(office: OwnCompetitionOffice; competition: CompetitionId;
                   entrants: seq[ClubId]) =
  template campaign: untyped = office.campaign(competition)
  template facts: untyped = office.world.game.competitions[competition]
  campaign.entrants = entrants
  campaign.entered = 0
  campaign.draw.setLen(0)
  office.noteTeamsLeft(competition)
  campaign.seeds.setLen(0)
  facts.currentRound = 0
  facts.lastMatch = none(Date)
  for table in campaign.tables.mitems:
    for line in table.lines.mitems: line = Standing()
    table.news = nothingNew

method readEntrants(office: OwnCompetitionOffice; competition: CompetitionId): seq[ClubId] =
  office.campaign(competition).entrants

method addEntrant(office: OwnCompetitionOffice; competition: CompetitionId; team: ClubId) =
  office.campaign(competition).entrants.add team
  office.noteTeamsLeft(competition)

method replaceEntrants(office: OwnCompetitionOffice; cup: CompetitionId; teams: seq[ClubId]) =
  office.campaign(cup).entrants = teams
  office.noteTeamsLeft(cup)

method enterDraw(office: OwnCompetitionOffice; competition: CompetitionId; teams: seq[ClubId]) =
  for team in teams: office.campaign(competition).draw.add Tie(home: Contender(team: some(team)))
  office.campaign(competition).entered += teams.len
  office.noteTeamsLeft(competition)

method beginRound(office: OwnCompetitionOffice; cup: CompetitionId; round: int) =
  template draw: untyped = office.campaign(cup).draw
  draw.setLen(draw.len div 2)
  office.noteTeamsLeft(cup)
  office.world.game.competitions[cup].currentRound = round

method beginKnockout(office: OwnCompetitionOffice; cup: CompetitionId; round: int;
                     teams: seq[ClubId]) =
  office.campaign(cup).draw.setLen(0)
  for team in teams: office.campaign(cup).draw.add Tie(home: Contender(team: some(team)))
  office.noteTeamsLeft(cup)
  office.world.game.competitions[cup].currentRound = round

method readContenders(office: OwnCompetitionOffice; cup: CompetitionId): seq[Contender] =
  office.campaign(cup).contenders

method readTies(office: OwnCompetitionOffice; cup: CompetitionId): seq[Tie] =
  office.campaign(cup).ties

method putFirst(office: OwnCompetitionOffice; cup: CompetitionId; winner, loser: ClubId;
                count: int) =
  ## One who is not among them counts as the very first.
  template draw: untyped = office.campaign(cup).draw
  var places: array[MatchSide, int]
  for (side, team) in [(homeSide, winner), (awaySide, loser)]:
    for line in 0 ..< min(count, draw.len):
      if draw[line].home.team == some(team): places[side] = line
  if places[homeSide] <= places[awaySide]: return
  draw[places[awaySide]].home.team = some(winner)
  draw[places[homeSide]].home.team = some(loser)

method storeTies(office: OwnCompetitionOffice; cup: CompetitionId; ties: seq[Tie]) =
  for line, tie in ties: office.campaign(cup).draw[line] = tie

method noteArranged(office: OwnCompetitionOffice; cup: CompetitionId; tie: int) =
  office.campaign(cup).draw[tie].isArranged = true

method storeSeeds(office: OwnCompetitionOffice; cup: CompetitionId; seeds: seq[Seed]) =
  office.campaign(cup).seeds = seeds

method readSeeds(office: OwnCompetitionOffice; cup: CompetitionId): seq[Seed] =
  office.campaign(cup).seeds

method readLosers(office: OwnCompetitionOffice; cup: CompetitionId): array[MatchSide, ClubId] =
  let losers = office.campaign(cup).losers
  [homeSide: losers[0], awaySide: losers[1]]

method noteLoser(office: OwnCompetitionOffice; cup: CompetitionId; team: ClubId) =
  ## Nobody asks for those of other cups.
  template losers: untyped = office.campaign(cup).losers
  if office.world.game.isOneOf(cup, tournaments) and losers.len < mostLosers: losers.add team

method forgetLosers(office: OwnCompetitionOffice; cup: CompetitionId) =
  office.campaign(cup).losers.setLen(0)

method countLateEntrants(office: OwnCompetitionOffice): int = office.world.lateEntrants

method storeLateEntrants(office: OwnCompetitionOffice; count: int) =
  office.world.lateEntrants = count

# Days and grounds

method isOpen(office: OwnCompetitionOffice; date: Date; division: CompetitionId): bool =
  office.world.calendar.useOf(date, division) == freeDay

method reserveDay(office: OwnCompetitionOffice; date: Date; division: CompetitionId;
                  isPause: bool) =
  office.world.calendar.setUse(date, division, if isPause: restDay else: takenDay)

method chooseHostGrounds(office: OwnCompetitionOffice; competition: CompetitionId) =
  ## A smaller tournament leaves the last ones of the greater one before it as they are.
  let world = office.world
  let chosen = world.game.chooseHostGrounds(competition)
  world.hostGrounds = chosen & world.hostGrounds[min(chosen.len, world.hostGrounds.len) .. ^1]

method readHostGrounds(office: OwnCompetitionOffice): seq[ClubId] = office.world.hostGrounds

# The past

method readLastFinal(office: OwnCompetitionOffice; competition: CompetitionId): LastFinal =
  template finals: untyped = office.campaign(competition).finals
  if finals.len == 0: LastFinal(winner: nobody, second: nobody)
  else: LastFinal(winner: finals[0].winner.get(nobody), second: finals[0].runnerUp.get(nobody))

method keepHistory(office: OwnCompetitionOffice; competition: CompetitionId;
                   winner, second: ClubId; hasFinal, isShared: bool) =
  template finals: untyped = office.campaign(competition).finals
  let host = if hasFinal: office.world.game.competitions[competition].host else: none(ClubId)
  finals.insert PastFinal(year: office.world.game.today.get.year, host: host,
                          winner: some(winner), runnerUp: some(second), isShared: isShared)
  if finals.len > mostFinals: finals.setLen(mostFinals)

method readSeason(office: OwnCompetitionOffice; team: ClubId): SeasonBook =
  office.world.readSeason(team)

method storeSeason(office: OwnCompetitionOffice; team: ClubId; book: SeasonBook) =
  office.world.storeSeason(team, book)

method notePointsForCountry(office: OwnCompetitionOffice; team: ClubId; points: int) =
  template season: untyped = office.world.clubAnnals[team].europeanSeasons[0]
  inc season.matches
  season.points += points

method forgetInternationals(office: OwnCompetitionOffice) =
  for player in office.world.game.players.items.mitems: reset player.nationalSeason

# Managers and money

func toNote(event: CareerEvent; facts: seq[int]): CareerNote =
  ## What is kept of the numbers about something that has happened.
  result = CareerNote(event: event)
  if event in {reachedRound .. wasRelegated}: result.competition = some(CompetitionId(facts[0]))
  if event in {reachedRound, leftCup, finishedLeague}: result.number = facts[1]

method noteInCareer(office: OwnCompetitionOffice; team: ClubId; event: CareerEvent;
                    facts: seq[int]) =
  office.world.noteInCareer(office.world.game, team, event.toNote(facts))

method releaseManager(office: OwnCompetitionOffice; team: ClubId) =
  let news = News()
  office.world.letManagerGo(team, news)
  news.show(office.display)

method readRewards(office: OwnCompetitionOffice; competition: CompetitionId): Rewards =
  template campaign: untyped = office.campaign(competition)
  Rewards(photo: campaign.photo, perPoint: campaign.pointMoney, forWinner: campaign.winnerMoney)

method limitWage(office: OwnCompetitionOffice; team: ClubId): float =
  office.world.game.affordableWage(team, office.world.findStanding(team))

method payForPlace(office: OwnCompetitionOffice; team: ClubId; amount: float;
                   competition: CompetitionId; place: int) =
  office.doors.payForPlace(team, amount, competition, place)

# Names and photos

method choosePhoto(office: OwnCompetitionOffice; photo: Photo) =
  office.doors.showPhoto(@[photo.file])

func findNamed(index: var Option[NameIndex]; world: World; holder: NameHolder;
               name: string): Option[ClubId] =
  if index.isNone: index = some(world.names.index(holder))
  index.get.findTeam(name)

method findTeamNamed(office: OwnCompetitionOffice; name: string): Option[ClubId] =
  office.clubNames.findNamed(office.world, clubs, name)

method findCountryNamed(office: OwnCompetitionOffice; name: string): ClubId =
  office.countryNames.findNamed(office.world, nations, name).get(nobody)
