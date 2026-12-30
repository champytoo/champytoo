## Competitions, their hosts and the days of a season, in games that were created without the
## original.
##
## Needs nothing of the original.

import std/[options, sequtils]
import helpers/[displays, invented_worlds, suites]
import io/game_files
import play/doors
import play/competitions/[competitions_today, european_cups, organizer, playoffs]
import sim/[calendar, football_year, games, name_book, random, teams]
import sim/competitions/[competition_ranks, european_cups, friendlies, group_stages, rounds]
import sim/countries/tournaments
import sim/matches/grounds
import sim/teams/team_kinds
import ui/[display, fixtures, lettering, page]
import world/[creation, worlds]

# --- In a game ---
# Competitions in a game that was created without the original: what no season beside the original
# shows, or what the port does better there.

proc newDisplay(): Display = newQuietDisplay(readGameFonts().measure)

suite "competitions without the original":
  test "do not take the World Cup for a cup of a country without leagues":
    # Such a cup has no number of its own.
    let game = newInventedWorld({england}).game
    let (first, english) = (game.famous[worldCup], game.famous[faCup])
    check game.famous[frenchCup] == first
    check not game.isOneOf(first, {frenchCup, faCup})
    check game.isOneOf(first, {frenchCup, worldCup}) and game.isOneOf(english, {frenchCup, faCup})

  test "let two clubs of Italy play for the title and against relegation":
    const
      lastLeagueDay = Date(year: 1998, month: 5, day: 4)
      nextSunday = Date(year: 1998, month: 5, day: 10)
    let (world, display) = (newInventedWorld({italy}), newDisplay())
    let organizer = world.newOrganizer(display, newDoors())
    organizer.playToday # which begins the season
    world.game.today = some(lastLeagueDay.dayAfter)
    for plan in deciderPlans:
      if plan.league != italianFirst: continue
      let (cup, league) = (world.game.famous[plan.cup], world.game.famous[plan.league])
      world.game.competitions[league].lastMatch = some(lastLeagueDay)
      template table: untyped = world.campaigns[league].tables[0]
      for line in table.lines.mitems: line.played = table.matches
      let line = plan.upperLine(table)
      for tied in [line, line + 1]: table.lines[tied].fate = inPlayoffs
      organizer.holdDecider(plan)
      let fixtures = world.calendar.fixturesOn(nextSunday).filterIt(it.competition == cup)
      check fixtures.len == 1 and
        fixtures[0].teams == [table.lines[line].club, table.lines[line + 1].club]

  test "know that a match for the title is no cup, also in Portugal":
    let game = newInventedWorld({italy, portugal}).game
    for plan in deciderPlans: check game.isPlayoff(game.famous[plan.cup])

  test "let Anderlecht play in Europe, unless the original's ban is kept":
    const season = 1998
    for kept in [{}, {anderlechtBan}]:
      let (world, display) = (newInventedWorld({netherlands}), newDisplay())
      let organizer = world.newOrganizer(display, newDoors(), kept)
      (world.game.season, world.game.today) = (season, some(seasonStart.dateIn(season)))
      let club = world.game.findTeam(bannedClubIn(season)).get
      let cup = world.game.famous[cupWinnersCupPlan.plan.cup]
      world.campaigns[cup].finals.insert PastFinal(
        year: season, winner: some(club), runnerUp: some(club))
      organizer.playToday(cupWinnersCupPlan.plan.cup)
      check (club in organizer.entrantsOf(cup)) == (kept == {})

  test "do without a holder who is banned":
    # The original never came to an end when it was the holder of the Champions League.
    const season = 1998
    const countriesTooMany = ["Liechtenstein", "San Marino", "Luxembourg"]
      ## In the invented game they have clubs too, for whom the cups have no places. Let them be
      ## elsewhere.
    let (world, display) = (newInventedWorld({netherlands, belgium, portugal}), newDisplay())
    for name in countriesTooMany:
      world.game.clubs[world.game.findTeam(name).get].continent = some(oceania)
    let organizer = world.newOrganizer(display, newDoors(), {anderlechtBan})
    (world.game.season, world.game.today) = (season, some(seasonStart.dateIn(season)))
    let banned = world.game.findTeam(bannedClubIn(season)).get
    check organizer.findTeamNamed(bannedClubIn(season)) == some(banned)
    let cups = [championsLeaguePlan, cupWinnersCupPlan, uefaCupPlan]
    for cup in cups:
      world.campaigns[world.game.famous[cup.plan.cup]].finals.insert PastFinal(
        year: season, winner: some(banned), runnerUp: some(banned))
    for cup in cups:
      organizer.playToday(cup.plan.cup)
      let entrants = organizer.entrantsOf(world.game.famous[cup.plan.cup])
      check entrants.len == cup.plan.teams
      check banned notin entrants

  test "let clubs of any country in when a database has too few elsewhere in Europe":
    let (world, display) = (newInventedWorld({netherlands, belgium, portugal}), newDisplay())
    template game: untyped = world.game
    let played = [netherlands, belgium, portugal].mapIt(some(game.leagues[it].nations[0]))
    for id in game.clubs.ids:
      if not game.isNational(id) and game.clubs[id].nation notin played:
        game.clubs[id].nation = played[0]
    let organizer = world.newOrganizer(display, newDoors())
    game.today = some(seasonStart.dateIn(game.season))
    var known: seq[ClubId]
    for cup in [championsLeaguePlan, cupWinnersCupPlan, uefaCupPlan]:
      organizer.playToday(cup.plan.cup)
      let entrants = organizer.entrantsOf(game.famous[cup.plan.cup])
      check entrants.len == cup.plan.teams
      check entrants.countIt(game.clubs[it].nation == played[0]) > cup.plan.teams div 2
      known.add entrants
    check known.deduplicate.len == known.len

  test "find an opponent for the best club of Europe when a database has few in South America":
    for (gone, isHeld) in [(@["Brazil", "Uruguay"], true),
                           (@["Brazil", "Argentina", "Uruguay"], false)]:
      for seed in 1'u32 .. 5: # chance chooses the country
        let (world, display) = (newInventedWorld({england}), newDisplay())
        let countries = gone.mapIt(world.game.findTeam(it).get)
        for id in world.game.clubs.ids:
          template nation: untyped = world.game.clubs[id].nation
          if not world.game.isNational(id) and nation.isSome and nation.get in countries:
            nation = none(ClubId)
        world.random = Random(state: seed)
        let organizer = world.newOrganizer(display, newDoors())
        world.game.today = some(seasonStart.dateIn(world.game.season))
        organizer.holdWorldClubCup
        let cup = world.game.famous[worldClubCup]
        check (organizer.tiesOf(cup).len == 1) == isHeld

suite "friendly matches without the original":
  test "are said to be matches on the page of a day":
    # The original writes the last word of another list first, see `helpers/original_alone.nim`.
    let (world, display) = (newInventedWorld(), newDisplay())
    template game: untyped = world.game
    let clubs = world.clubsOf(englishPremier)
    let teams = [clubs[0], clubs[1]]
    let competition = game.findFriendlyCompetition(teams)
    # A game that is read has a round without a name there, one that the port made has none.
    for round in [0, game.competitions[competition].rounds.len]:
      let match = Fixture(competition: competition, round: round, teams: teams)
      var played = match
      played.isPlayed = true
      for (fixtures, line) in [(@[match], "Fixture"), (@[match, match], "Fixtures"),
                               (@[played], "Result"), (@[played, played], "Results")]:
        let page = display.lettering.dayPage(game, DayView(
          part: fixtures.mapIt(ListedMatch(fixture: it)), rows: 12, buttons: tableButton))
        check page.strokes.anyIt(it.kind == textStroke and it.text == line)

  test "stay friendly when young countries move to a ground":
    # In a new game they have no rounds at first.
    var matches = Competition()
    matches.moveToCountry(1)
    check matches.rounds == @[CompetitionRound(stage: friendlyMatch),
                              CompetitionRound(stage: friendlyMatch, groundRule: inHostCountry)]

# --- Hosts ---
# Who holds the World Cups and the European Championships: first the countries of the original's
# list, and then others that are drawn.

const
  draws = 300
  country = "Denmark"
  otherContinent = "Australia"
  seats = 40000

suite "hosts of tournaments":
  test "are planned until 2026":
    check findPlannedHost(2002, isWorldCup = true) == some("Japan")
    check findPlannedHost(2026, isWorldCup = true) == some("Mexico")
    check findPlannedHost(2030, isWorldCup = true).isNone
    check findPlannedHost(2024, isWorldCup = false) == some("Portugal")
    check findPlannedHost(2028, isWorldCup = false).isNone

  test "are then drawn from those with large grounds, but not from the last three":
    let world = create(NewWorld(leagues: {england}, random: Random(state: 1997),
                                readOfficial: openOfficial(inventedFolder)))
    template game: untyped = world.game
    for name in [country, otherContinent]:
      let nation = game.findTeam(name).get
      for id, club in game.clubs.items.mpairs:
        if club.nation == some(nation): club.seats = seats
    var random = Random(state: 1)
    for isWorldCup in [true, false]:
      let planned = listPlannedHosts(isWorldCup).mapIt(game.findTeam(it).get)
      let past = @[planned[^1], planned[^2], planned[^3], planned[0]]
      var hosts: seq[ClubId]
      for _ in 1 .. draws: hosts.add game.drawHost(isWorldCup, planned, past, random)
      check past[0 .. 2].allIt(it notin hosts)
      check planned[0] in hosts
      check game.findTeam(country).get in hosts
      check (game.findTeam(otherContinent).get in hosts) == isWorldCup

# --- Plans for a day ---
# What each kind of day brings, and when a season ends.

const
  ordinaryDay = @[competitionsGoOn, clubsLiveOn, playersLiveOn, boardsDecide, nextMatchesAreTold,
                  countriesNameSquads, clubsLookForPlayers, dayIsPlanned, matchesAreMoved,
                  matchesArePlayed, tablesAreOrdered, moreMatchesAreMoved, talksGoOn, dayEnds]
  englishYear = YearDay(leagues: {england}, hasPerson: true)
  lastPlan = DayPlan(endsSeason: true, endsYear: true, waitsForPlayer: true)

func listSteps(day: YearDay): seq[DayStep] =
  ## What such a day brings, if nothing changes meanwhile.
  result.add day.following(high(DayStep))
  while result[^1] != high(DayStep): result.add day.following(result[^1])

func on(day: YearDay; date, lastTurn: Date; plan = DayPlan()): YearDay =
  result = day
  (result.today, result.lastTurn, result.lastSaved, result.plan) = (date, lastTurn, date, plan)

func date(day, month, year: int): Date = Date(day: day, month: month, year: year)

suite "the plan of a day":
  test "has the steps of each kind of day":
    let (monday, before) = (date(3, 11, 1997), date(2, 11, 1997))
    check englishYear.on(monday, before).listSteps == ordinaryDay
    check englishYear.on(monday, before, DayPlan(waitsForPlayer: true)).listSteps.filterIt(
      it notin ordinaryDay) == @[menuOpens, squadsAreChecked, menuCloses]
    let lastOfMonth = englishYear.on(date(30, 11, 1997), before).listSteps
    check lastOfMonth.filterIt(it notin ordinaryDay) ==
      @[awardsOfMonthAreGiven, awardsOfMonthAreShown]
    check englishYear.on(date(30, 6, 1998), before).listSteps == ordinaryDay
    let seasonEnd = englishYear.on(date(15, 7, 1998), before, lastPlan).listSteps
    check seasonEnd.filterIt(it notin ordinaryDay) ==
      @[newYearIsSaved, menuOpens, squadsAreChecked, menuCloses, seasonIsSaved,
        awardsOfYearAreGiven, awardsOfYearAreShown, seasonEnds, booksAreClosed]
    check clubsLookForPlayers notin seasonEnd
    let seasonStart = englishYear.on(date(16, 7, 1998), before).listSteps
    check seasonStart[0] == newSeasonBegins and clubsLookForPlayers notin seasonStart

  test "waits for a summer tournament before the season ends":
    func ends(day, month, year: int): bool =
      let date = date(day, month, year)
      englishYear.on(date, date).planDay(Outlook(hasMatches: false)).endsSeason
    check ends(1, 6, 1997)
    check not ends(1, 6, 1998) and not ends(14, 7, 1998) and ends(15, 7, 1998)
