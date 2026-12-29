## Competitions in a game that was created without the original: what no season beside the original
## shows, or what the port does better there.
##
## Needs nothing of the original.

import std/[options, sequtils]
import play/doors
import play/competitions/[competitions_today, european_cups, organizer, playoffs]
import invented_worlds, quiet_display, suites
import sim/[calendar, name_book]
import sim/competitions/[european_cups, friendlies, group_stages, rounds]
import sim/matches/grounds
import sim/teams
import sim/teams/team_kinds
import ui/[display, fixtures, lettering, page]
import world/worlds

proc newDisplay(): Display = newQuietDisplay(readGameFonts().measure)

proc nameBanned(world: World; season: int): ClubId =
  ## Give a Dutch club the name of the one that was banned from Europe, as nobody else has it.
  result = world.clubsOf(dutchFirst)[0]
  discard world.names.share(bannedClubIn(season), clubs, int(result))

suite "competitions without the original":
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

  test "let Anderlecht play in Europe, unless the original's ban is kept":
    const season = 1998
    for kept in [{}, {anderlechtBan}]:
      let (world, display) = (newInventedWorld({netherlands}), newDisplay())
      let organizer = world.newOrganizer(display, newDoors(), kept)
      (world.game.season, world.game.today) = (season, some(seasonStart.dateIn(season)))
      let club = world.nameBanned(season)
      let cup = world.game.famous[cupWinnersCupPlan.plan.cup]
      world.campaigns[cup].finals.insert PastFinal(
        year: season, winner: some(club), runnerUp: some(club))
      organizer.playToday(cupWinnersCupPlan.plan.cup)
      check (club in organizer.entrantsOf(cup)) == (kept == {})

  test "do without a holder who is banned":
    # The original never came to an end when it was the holder of the Champions League.
    const season = 1998
    const countriesTooMany = ["Liechtenstein", "San Marino"]
      ## In the invented game they have clubs too, for whom the cups have no places.
    let (world, display) = (newInventedWorld({netherlands, belgium, portugal}), newDisplay())
    for name in countriesTooMany:
      world.game.clubs[world.game.findTeam(name).get].continent = none(Continent)
    let organizer = world.newOrganizer(display, newDoors(), {anderlechtBan})
    (world.game.season, world.game.today) = (season, some(seasonStart.dateIn(season)))
    let banned = world.nameBanned(season)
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
    # The original writes the last word of another list first, see `tests/original_alone.nim`.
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
