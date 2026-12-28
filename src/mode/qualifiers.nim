## The qualifiers for the World Cup and the European Championship: nine groups of European
## countries, drawn in one winter and played in the two seasons that follow.

import std/[options, sequtils]
import ../sim/[qualifiers_1997, random, round_robin, season_days, teams,
    tournaments]
import ../ui/display
import arranging, competition_office, cups, fixture_office, free_days, groups,
    league_season, national_matches, seeding

const
  drawDay = on(1, 2)
  knownYear = 1997 ## In this one, the qualifiers are halfway through when the game begins.
  notMoved = {5, 6} ## months in which the matches stay on their days

func isPlayedHere(plan: QualifierPlan; season: int): bool = season.inFourYears in plan.seasons

proc findCountries(office: CompetitionOffice; plan: QualifierPlan): seq[ClubId] =
  ## All of Europe, except those who are in the finals anyway.
  office.refreshClubs
  let finals = office.game.famous[plan.finals]
  var without = @[office.game.competitions[finals].host]
  if plan.hasHolder: without.add some(office.readLastFinal(finals).winner)
  result = @[]
  for id, club in office.game.clubs:
    if club.continent == some(europe) and not club.isUnder21 and some(id) notin without:
      result.add id

proc makeGroupsSmaller(office: CompetitionOffice; cup: CompetitionId; plan: QualifierPlan;
                       entrants: int) =
  ## The first groups have one team less if there are not enough for all.
  let places = office.game.competitions[cup].groups * plan.groups.size
  for group in 0 ..< office.game.competitions[cup].groups:
    if entrants >= places - group: continue
    var table = office.readTable(cup, group)
    table.lines.setLen(plan.groups.size - 1)
    table.matches -= 2
    office.storeTable(cup, group, table)

proc listTeams(office: CompetitionOffice; cup: CompetitionId): seq[ClubId] =
  ## The teams of all groups. The matches are found by this list, as the tables change.
  result = @[]
  for group in 0 ..< office.game.competitions[cup].groups:
    result.add office.readTable(cup, group).lines.mapIt(it.club)

proc drawQualifiers(office: CompetitionOffice; display: Display; plan: QualifierPlan) =
  let cup = office.game.famous[plan.cup]
  office.startSeason(cup, office.findCountries(plan))
  office.prepareGroups(cup, plan.groups)
  let entrants = office.readEntrants(cup)
  office.makeGroupsSmaller(cup, plan, entrants.len)
  office.expect(cup, entrants)
  office.orderByRecord(cup)
  var levels: seq[int]
  for line in 0 ..< plan.groups.size:
    for group in 0 ..< office.game.competitions[cup].groups:
      if line < office.readTable(cup, group).lines.len: levels.add line + 1
  office.seed(display, cup, levels)
  office.enterDraw(cup, office.readEntrants(cup))
  office.fillGroups(cup, plan.groups)
  office.beginKnockout(cup, 0, office.listTeams(cup))
  office.tellGroups(display, cup)

proc spread(office: CompetitionOffice; game: Game; drift: Drift;
            teams: array[MatchSide, ClubId]; date: Date): Date =
  ## Matches of countries whose leagues are not played need not all be on the same day.
  const mostDays = 5
  result = date
  if game.isPlayed(teams[homeSide]) or game.isPlayed(teams[awaySide]): return
  var random = office.readRandom
  let isMoved = drift == always or random.below(2) != 0
  if isMoved and date.month notin notMoved: result = date.daysLater(-random.below(mostDays))
  office.storeRandom(random)

proc arrangeSeason(office: CompetitionOffice; display: Display; plan: QualifierPlan;
                   rounds: Slice[int]) =
  ## Put the matches of one season into the calendar.
  let game = office.readGame
  let cup = office.game.famous[plan.cup]
  let teams = office.readContenders(cup).mapIt(it.team.get)
  let sizes = toSeq(0 ..< office.game.competitions[cup].groups).mapIt(
    office.readTable(cup, it).lines.len)
  var first = 0
  for size in sizes:
    for i, lines in listMatches(size, meetings = 2):
      let round = i div (size div 2)
      if round >= 2 * (sizes[^1] - 1): break
      if round notin rounds: continue
      let match = [teams[first + lines[homeSide]], teams[first + lines[awaySide]]]
      let date = office.spread(game, plan.drift, match,
                               office.game.competitions[cup].rounds[round].date.get)
      office.arrangeWithUnder21(display, game,
                                Proposal(competition: cup, round: round, teams: match), date)
    first += size

proc beginSeason(office: CompetitionOffice; display: Display; plan: QualifierPlan) =
  ## Half of the matches are in each season.
  let season = office.game.season.inFourYears
  if season == plan.seasons[0]:
    for name in plan.replaced: office.startSeason(office.game.famous[name], @[])
    office.forgetInternationals
  let cup = office.game.famous[plan.cup]
  let own = plan.matchesOf(season)
  office.planRounds(cup, plan.rounds)
  for round in 0 .. plan.rounds.high:
    if round notin own: office.game.competitions[cup].rounds[round].date = none(Date)
  office.storeCompetition(cup)
  office.keepLeaguesFree(cup, 0 .. plan.rounds.high, aroundInternationals, isPause = true)
  office.arrangeSeason(display, plan, own)

proc fillKnownTables(office: CompetitionOffice; cup: CompetitionId; plan: GroupPlan) =
  ## Begin with the tables as they were in truth.
  office.startSeason(cup, @[])
  office.prepareGroups(cup, plan)
  for group, standings in tablesOf1997:
    var table = office.readTable(cup, group)
    table.lines.setLen(standings.len)
    table.matches -= 2 * (plan.size - standings.len)
    for i, known in standings:
      template line: untyped = table.lines[i]
      line.club = office.findCountryNamed(known.country)
      line.home = Balance(won: known.won, drawn: known.drawn, lost: known.lost,
                          scored: known.scored, conceded: known.conceded)
      (line.played, line.points) = (known.played, known.points)
    office.storeTable(cup, group, table)

proc beginAsKnown(office: CompetitionOffice; display: Display; plan: QualifierPlan) =
  ## Go on from where the qualifiers were in truth when the game begins.
  let cup = office.game.famous[plan.cup]
  office.fillKnownTables(cup, plan.groups)
  office.planRounds(cup, roundsOf1997)
  office.keepLeaguesFree(cup, 0 .. roundsOf1997.high, aroundInternationals, isPause = true)
  let game = office.readGame
  for match in matchesOf1997:
    let teams = [office.findCountryNamed(match.home), office.findCountryNamed(match.away)]
    office.arrangeWithUnder21(display, game, Proposal(competition: cup, teams: teams),
                              Date(day: match.day, month: match.month, year: knownYear))

proc playQualifiers*(office: CompetitionOffice; display: Display; plan: QualifierPlan) =
  ## What the qualifiers do every day.
  let today = office.game.today.get
  let season = office.game.season
  let isKnown = plan.cup == worldCupQualifiers and season == knownYear
  if today.isOn(seasonStart) and isKnown: office.beginAsKnown(display, plan)
  if season.inFourYears == plan.drawnIn and today.isOn(drawDay):
    office.drawQualifiers(display, plan)
  if not plan.isPlayedHere(season): return
  if today.isOn(seasonStart) and not isKnown: office.beginSeason(display, plan)
  office.judgeGroups(display, office.game.famous[plan.cup], plan.groups)
