## A new game, made from the official files alone: its competitions, its past and its first day.

import std/[algorithm, options, sequtils, sugar, tables]
import ../io/game_files
import ../sim/[bugs, teams]
import ../sim/competitions/[competition_ranks, european_cups, official_competitions]
import ../sim/countries/tournaments
import ../sim/players/health
import ../sim/start/[beginnings, entries, first_day, missing_facts, profiles]
import ../sim/transfers/[market, moves, squad_planning, wages]
import bookkeeping, landmarks, new_people, worlds
from ../sim/transfers/worth import misjudgements

export bugs, game_files

# --- Last winners ---
# Who won the last leagues and cups if the database has other clubs than the real ones. The first
# season cannot begin without: the winners play for the super cups, and in Europe.

func rankClubs(game: Game; country: Country): seq[ClubId] =
  ## The clubs of the best division, by their places in the last season.
  let division = game.famous[topDivisions[country]]
  var places: seq[tuple[place: int; id: ClubId]]
  for id, club in game.clubs:
    if club.division == some(division): places.add (int(club.lastPosition), id)
  places.sortedByIt(it.place).mapIt(it.id)

func isClub(game: Game; id: Option[ClubId]): bool =
  id.isSome and game.isReal(id.get) and not game.isNational(id.get)

func rankInEurope(game: Game): seq[ClubId] =
  var fames: seq[tuple[reputation: int; id: ClubId]]
  for id, club in game.clubs:
    if game.isClub(some(id)) and club.nation.isSome and not club.isReserveTeam and
        game.clubs[club.nation.get].continent == some(europe):
      fames.add (int(club.reputation), id)
  fames.sortedByIt(-it.reputation).mapIt(it.id)

proc award(world: World; names: openArray[FamousCompetition]; ranking: seq[ClubId]) =
  ## Let two others of the best have played each last final whose winner or loser is not there. Such
  ## a name can also be taken for a country's: Roma, without a club of that name, for Romania. If
  ## the game begins in another season than 1997, nobody has written down any last final.
  let lastYear = world.game.firstSeason
  for i, name in names:
    template finals: untyped = world.campaigns[world.game.famous[name]].finals
    if finals.len == 0: continue
    if lastYear == usualSeason.first and world.game.isClub(finals[0].winner) and
        world.game.isClub(finals[0].runnerUp): continue
    if ranking.len < 2 * i + 2: return
    if lastYear != usualSeason.first: finals.insert PastFinal(year: lastYear)
    finals[0].winner = some(ranking[2 * i])
    finals[0].runnerUp = some(ranking[2 * i + 1])

proc awardLastTitles(world: World) =
  template game: untyped = world.game
  for country, league in game.leagues:
    if not league.isPlayed: continue
    var names = @[topDivisions[country], nationalCups[country]]
    let leagueCup = leagueCupFor(country, usualSeason.first)
    if leagueCup.isSome: names.add leagueCup.get
    world.award(names, game.rankClubs(country))
  world.award([championsLeague, cupWinnersCup, uefaCup], game.rankInEurope)

# --- New competitions ---
# The competitions of a new game.

proc addCompetition(world: World; official: OfficialCompetition) =
  world.game.competitions.add official.competition
  let table = LeagueTable(pointsPerWin: official.competition.pointsPerWin)
  world.campaigns.add Campaign(
    tables: newSeqWith(official.competition.groups, table), photo: official.photo,
    pointMoney: official.pointMoney, winnerMoney: official.winnerMoney)

proc addYoungMatches*(world: World) =
  ## Add the matches of players under 21 to a game without them, as those before 97/98 were. There
  ## are no teams for them, but the rules would take another competition for this one.
  let number = world.game.competitions.len
  for official in officialCompetitions({}):
    if official.mark != competitionMarks[under21Matches]: continue
    for text in official.texts: discard world.names.share(text, competitions, number)
    world.addCompetition official
    world.game.famous[under21Matches] = CompetitionId(number)

proc addCompetitions(world: World) =
  ## All of them, but without who has won them before: there are no teams yet.
  let officials = officialCompetitions(world.game.playedLeagues)
  for _ in 1 .. 2: # the original names them once more when it has the teams
    for number, official in officials:
      for text in official.texts: discard world.names.share(text, competitions, number)
  var numbers: Table[string, CompetitionId]
  for number, official in officials:
    numbers[official.mark] = CompetitionId(number)
    world.addCompetition official
  world.game.findCompetitions(numbers)

proc addPastFinals(world: World; mixesUpClubs: bool) =
  ## Who has won each competition in the years before, now that there are teams.
  let (clubsByName, nationsByName) = (world.names.index(clubs), world.names.index(nations))
  let unknown = clubsByName.findUnknownClub
  let finals = readPastFinals()
  for number, official in officialCompetitions(world.game.playedLeagues):
    let isOfNations = official.competition.kind == international
    func find(name: string): Option[ClubId] =
      let wanted = if mixesUpClubs: name.misname else: name
      let club = if isOfNations: none(ClubId) else: clubsByName.findTeam(wanted)
      some(if club.isSome: club.get else: nationsByName.findTeam(wanted).get(unknown))
    for final in finals.getOrDefault(official.mark):
      world.campaigns[CompetitionId(number)].finals.add PastFinal(
        year: final.year, host: (if final.host == "": none(ClubId) else: find(final.host)),
        winner: (if final.winner.isSome: find(final.winner.get) else: none(ClubId)),
        runnerUp: find(final.runnerUp), isShared: final.isShared)

# --- First days ---
# The first day of a new game: everybody gets what the official files do not say, and the clubs
# plan who is to come.

func nextWith(tournament: FourYears; season: int): int =
  ## The year in which a tournament is held next, at the end of a season.
  result = season
  while result.inFourYears != tournament: inc result
  inc result

proc chooseHosts(world: World) =
  ## Decide where the next World Cup and the next European Championship are held. The first ones
  ## after 1997 are in France and in the Netherlands.
  template game: untyped = world.game
  let countries = world.names.index(nations)
  for (cup, season, known) in [(worldCup, withWorldCup, france),
                               (europeanChampionship, withEuropeanChampionship, netherlands)]:
    let isWorldCup = cup == worldCup
    let planned = findPlannedHost(season.nextWith(game.firstSeason), isWorldCup)
    let host =
      if game.firstSeason == usualSeason.first: game.leagues[known].nations[0]
      elif planned.isSome: countries.findTeam(planned.get).get
      else: game.drawHost(isWorldCup, listPlannedHosts(isWorldCup).mapIt(
        countries.findTeam(it).get), past = @[], world.random)
    game.competitions[game.famous[cup]].host = some(host)
  game.competitions[game.famous[worldCupPlayoffs]].host = game.competitions[
    game.famous[worldCup]].host

proc beginTeams(world: World) =
  ## Set the date, and let all teams be complete.
  template game: untyped = world.game
  game.beginCalendar
  for id in game.clubs.ids:
    game.completeTeam(id, world.random)
    game.beginTeam(id, world.random)
    for points in world.clubAnnals[id].europeanPoints.mitems: points = game.clubs[id].europeanPoints
  world.chooseHosts
  game.sortByName

proc beginPlayer*(world: World; market: var Market; id: PlayerId; others: Others; books: Books;
                  isNewcomer: bool; misjudged: set[Misjudgement];
                  random: var Random): Option[PlayerId] =
  ## Make up what is not known of somebody who comes into the game. Returns who else has changed.
  template game: untyped = market.game
  var player = game.complete(id, others, market.kept, random)
  let beginning = game.begin(id, player, others, isNewcomer, misjudged, random)
  result = none(PlayerId)
  if beginning.exchange.isSome:
    let (other, ability) = (beginning.exchange.get.player, beginning.exchange.get.ability)
    game.players[other].ability = ability
    result = some(other)
  world.playerAnnals[id].habits = beginning.habits
  player.lastPlaces = beginning.habits.places
  game.players[id] = player
  if beginning.wayOut.isSome: market.release(id, beginning.wayOut.get, books)

proc beginClubs(world: World; market: var Market) =
  ## Let the managers come, the clubs train, and their players sign contracts.
  template game: untyped = market.game
  for id in game.managers.ids: game.completeManager(id, world.random)
  let keepHabits: KeepHabits = proc (id: PlayerId; place: int) =
    world.playerAnnals[id].habits.settleIn(place)
  for id in game.clubs.ids: # nobody is in the table of a division yet
    game.beginClub(id, none(TablePlace), keepHabits, market.kept, world.random)
  market.lookAgain
  for id in game.players.ids:
    market.signFirstContract(id, world.random)
    game.players[id].lastPlaces = world.playerAnnals[id].habits.places

proc beginGame*(world: World; misjudged: set[Misjudgement]; kept: set[Bug]) =
  ## Do all of it. What is `misjudged` stays wrong, and so do the bugs that are `kept`.
  world.beginTeams
  let books = world.openBooks(marksExchanges = false, tell = nil)
  world.withMarket(market):
    market.kept = kept
    # Everybody is made after those before them, and like some of them.
    var profiles = collect(for id in market.game.players.ids: market.game.profile(id))
    let others = Others(count: profiles.len, look: proc (id: PlayerId): Profile =
      profiles[int(id)])
    for id in market.game.players.ids:
      let other = world.beginPlayer(market, id, others, books, isNewcomer = false,
                                    misjudged, world.random)
      profiles[int(id)] = market.game.profile(id)
      if other.isSome: profiles[int(other.get)] = market.game.profile(other.get)
    world.beginClubs(market)
    market.planAllSquads(books.releaser, world.random)

# --- Steps ---
# All that has to be done for a new game, step by step, so that the player can be told.

type
  LoadingStep* = enum
    ## What is done for a new game, in this order, as the player is told.
    loadCompetitions = "Loading Competition Data", loadTeams = "Loading Team Data"
    loadPlayers = "Loading Player Data", loadManagers = "Loading Manager Data"
    loadNames = "Extra Names", loadFacts = "Match Facts", loadClubHistories = "Club Histories"
    loadPlayerHistories = "Player Histories", loadManagerHistories = "Manager Histories"
    loadCommentary = "Match Commentary", beginGame = "Initializing Game"
  NewWorld* = object
    ## What a player chooses, and what comes from elsewhere.
    leagues*: set[Country]
    choices*: set[GameChoice]
    random*: Random
    readOfficial*: ReadOfficial
    kept*: set[Bug] ## of the original that stay

proc setUp*(wanted: NewWorld): World =
  ## A world that nobody is in.
  result = World(random: wanted.random)
  for country in wanted.leagues: result.game.leagues[country].isPlayed = true
  result.game.choices = wanted.choices
  result.game.firstSeason = wanted.readOfficial.readSeason.first
  result.game.isBeingSetUp = true
  result.game.hasForeignerRule = true

proc layOutTrophies(world: World) =
  ## Nobody has won anything yet.
  for month in world.trophies.months.mitems:
    for country, league in world.game.leagues:
      if league.isPlayed: month[country].setLen(league.divisions.len)

const emptySteps* = {loadFacts, loadClubHistories, loadManagerHistories, loadCommentary}
  ## The original makes files then, for which a game here has no need. So the player is not told.

proc load*(world: World; wanted: NewWorld; step: LoadingStep) =
  ## Do one step on the way to the first day of the game, after `setUp`.
  let kept = wanted.kept
  case step
  of loadCompetitions: world.addCompetitions
  of loadTeams:
    world.addTeams(wanted.readOfficial, mixesUpClubs = mixedUpClubs in kept)
    world.addPastFinals(mixesUpClubs = mixedUpClubs in kept)
    world.awardLastTitles
  of loadPlayers: world.addPlayers(wanted.readOfficial)
  of loadManagers:
    world.addManagers(wanted.readOfficial, mixesUpDates = mixedUpStartDates in kept)
  of loadNames: world.addExtraNames(wanted.readOfficial)
  of loadPlayerHistories:
    world.addCareers(wanted.readOfficial, losesSingleNames = lostCareers in kept,
                     keepsWrongYears = wrongCareerYears in kept)
  of loadFacts, loadClubHistories, loadManagerHistories, loadCommentary:
    discard # the original makes files for these; here they are empty, or not of this game
  of beginGame:
    world.layOutTrophies
    world.beginGame(kept.misjudgements, kept)

proc endSetUp*(world: World) =
  ## The game can be played now.
  world.game.isBeingSetUp = false
  world.lastSave = world.game.today

proc create*(wanted: NewWorld): World =
  ## The world on the first day of the game.
  result = wanted.setUp
  for step in LoadingStep: result.load(wanted, step)
  result.endSetUp
