## The qualifiers for the World Cup and the European Championship: nine groups of European
## countries, drawn in one winter and played in the two seasons that follow.

import std/[options, sequtils]
import ../../sim/[calendar, random, teams]
import ../../sim/competitions/[former_cups, league_plans, standings]
import ../../sim/countries/[qualifiers_1997, tournaments]
import ../competitions/[cups, groups, league_season, organizer]
import ../matches/arranging
import between_countries, national_matches

const
  drawDay = on(1, 2)
  groupCount = 9
  notMoved = {5, 6} ## months in which the matches stay on their days

func isPlayedHere(plan: QualifierPlan; season: int): bool = season.inFourYears in plan.seasons

proc findCountries(organizer: Organizer; plan: QualifierPlan): seq[ClubId] =
  ## All of Europe, except those who are in the finals anyway.
  let finals = organizer.game.famous[plan.finals]
  var without = @[organizer.game.competitions[finals].host]
  if plan.hasHolder: without.add some(organizer.lastFinalOf(finals).winner)
  result = @[]
  for id, club in organizer.game.clubs:
    if club.continent == some(europe) and not club.isUnder21 and some(id) notin without:
      result.add id

proc makeGroupsSmaller(organizer: Organizer; cup: CompetitionId; plan: QualifierPlan;
                       entrants: int) =
  ## The first groups have one team less if there are not enough for all.
  let places = organizer.game.competitions[cup].groups * plan.groups.size
  for group in 0 ..< organizer.game.competitions[cup].groups:
    if entrants >= places - group: continue
    template table: untyped = organizer.tableOf(cup, group)
    table.lines.setLen(plan.groups.size - 1)
    table.matches -= 2

proc listTeams(organizer: Organizer; cup: CompetitionId): seq[ClubId] =
  ## The teams of all groups. The matches are found by this list, as the tables change.
  result = @[]
  for group in 0 ..< organizer.game.competitions[cup].groups:
    result.add organizer.tableOf(cup, group).lines.mapIt(it.club)

proc drawQualifiers(organizer: Organizer; plan: QualifierPlan) =
  let cup = organizer.game.famous[plan.cup]
  organizer.startSeason(cup, organizer.findCountries(plan))
  organizer.setGroupCount(cup, groupCount)
  organizer.prepareGroups(cup, plan.groups)
  let entrants = organizer.entrantsOf(cup)
  organizer.makeGroupsSmaller(cup, plan, entrants.len)
  organizer.expect(cup, entrants)
  organizer.orderByRecord(cup)
  var levels: seq[int]
  for line in 0 ..< plan.groups.size:
    for group in 0 ..< organizer.game.competitions[cup].groups:
      if line < organizer.tableOf(cup, group).lines.len: levels.add line + 1
  organizer.seed(cup, levels)
  organizer.enterDraw(cup, organizer.entrantsOf(cup))
  organizer.fillGroups(cup, plan.groups)
  organizer.beginKnockout(cup, 0, organizer.listTeams(cup))

proc spread(organizer: Organizer; drift: Drift; teams: array[MatchSide, ClubId];
            date: Date): Date =
  ## Matches of countries whose leagues are not played need not all be on the same day.
  template game: untyped = organizer.game
  const mostDays = 5
  result = date
  if game.isPlayed(teams[homeSide]) or game.isPlayed(teams[awaySide]): return
  let isMoved = drift == always or organizer.random.below(2) != 0
  if isMoved and date.month notin notMoved:
    result = date.daysLater(-organizer.random.below(mostDays))

proc arrangeSeason(organizer: Organizer; plan: QualifierPlan; rounds: Slice[int]) =
  ## Put the matches of one season into the calendar.
  let cup = organizer.game.famous[plan.cup]
  let teams = organizer.contendersOf(cup).mapIt(it.team.get)
  let sizes = toSeq(0 ..< organizer.game.competitions[cup].groups).mapIt(
    organizer.tableOf(cup, it).lines.len)
  var first = 0
  for size in sizes:
    for i, lines in listMatches(size, meetings = 2):
      let round = i div (size div 2)
      if round >= 2 * (sizes[^1] - 1): break
      if round notin rounds: continue
      let match = [teams[first + lines[homeSide]], teams[first + lines[awaySide]]]
      let date = organizer.spread(plan.drift, match,
                                  organizer.game.competitions[cup].rounds[round].date.get)
      organizer.arrangeWithUnder21(
        Proposal(competition: cup, round: round, teams: match), date)
    first += size

proc beginSeason(organizer: Organizer; plan: QualifierPlan) =
  ## Half of the matches are in each season.
  let season = organizer.game.season.inFourYears
  if season == plan.seasons[0]:
    for name in plan.replaced: organizer.startSeason(organizer.game.famous[name], @[])
    for player in organizer.game.players.items.mitems: reset player.nationalSeason
  let cup = organizer.game.famous[plan.cup]
  let own = plan.matchesOf(season)
  organizer.planRounds(cup, plan.rounds)
  for round in 0 .. plan.rounds.high:
    if round notin own: organizer.game.competitions[cup].rounds[round].date = none(Date)
  organizer.keepLeaguesFree(cup, 0 .. plan.rounds.high, aroundInternationals, isPause = true)
  organizer.arrangeSeason(plan, own)

proc fillKnownTables(organizer: Organizer; cup: CompetitionId; plan: GroupPlan) =
  ## Begin with the tables as they were in truth.
  organizer.startSeason(cup, @[])
  organizer.prepareGroups(cup, plan)
  for group, standings in tablesOf1997:
    template table: untyped = organizer.tableOf(cup, group)
    table.lines.setLen(standings.len)
    table.matches -= 2 * (plan.size - standings.len)
    for i, known in standings:
      template line: untyped = table.lines[i]
      line.club = organizer.findCountryNamed(known.country)
      line.home = Balance(won: known.won, drawn: known.drawn, lost: known.lost,
                          scored: known.scored, conceded: known.conceded)
      line.played = known.played
      line.points = known.points(hasExtraPoints = extraCzechPoints in organizer.kept)

proc beginAsKnown(organizer: Organizer; plan: QualifierPlan) =
  ## Go on from where the qualifiers were in truth when the game begins.
  let cup = organizer.game.famous[plan.cup]
  organizer.fillKnownTables(cup, plan.groups)
  organizer.planRounds(cup, roundsOf1997)
  organizer.keepLeaguesFree(cup, 0 .. roundsOf1997.high, aroundInternationals, isPause = true)
  for match in matchesOf1997:
    let teams = [organizer.findCountryNamed(match.home), organizer.findCountryNamed(match.away)]
    organizer.arrangeWithUnder21(Proposal(competition: cup, teams: teams),
                                 Date(day: match.day, month: match.month, year: yearOfTables))

func drawGoals(random: var Random; own, other: Club; isAtHome: bool): int =
  ## What a match without players may end like: a better country scores more.
  const (usual, perGoal) = (2, 40)
  random.below(max(1, usual + ord(isAtHome) + (own.standing - other.standing) div perGoal))

proc makeUpResults(organizer: Organizer; cup: CompetitionId; rounds: Slice[int]) =
  ## Fill the tables with results of matches that nobody has played.
  template game: untyped = organizer.game
  for group in 0 ..< game.competitions[cup].groups:
    let teams = organizer.tableOf(cup, group).lines.mapIt(it.club)
    for i, lines in listMatches(teams.len, meetings = 2):
      if i div (teams.len div 2) notin rounds: continue
      let (home, away) = (teams[lines[homeSide]], teams[lines[awaySide]])
      let goals = [organizer.random.drawGoals(game.clubs[home], game.clubs[away], isAtHome = true),
                   organizer.random.drawGoals(game.clubs[away], game.clubs[home], isAtHome = false)]
      for side in MatchSide:
        organizer.tableOf(cup, group).noteResult([home, away][ord(side)], goals, side)

proc beginInMiddle(organizer: Organizer; plan: QualifierPlan) =
  ## A game that begins in another year than 1997 has had no draw. In the second season of the
  ## qualifiers, half of the matches are over too.
  organizer.drawQualifiers(plan)
  if organizer.game.season.inFourYears == plan.seasons[1]:
    organizer.makeUpResults(organizer.game.famous[plan.cup], plan.matchesOf(plan.seasons[0]))

proc playQualifiers*(organizer: Organizer; plan: QualifierPlan) =
  ## What the qualifiers do every day.
  let today = organizer.game.today.get
  let season = organizer.game.season
  let plan = organizer.game.planNow(plan)
  let isKnown = plan.cup == worldCupQualifiers and organizer.game.knowsQualifiers
  if today.isOn(seasonStart) and isKnown: organizer.beginAsKnown(plan)
  if season.inFourYears == plan.drawnIn and today.isOn(drawDay):
    organizer.drawQualifiers(plan)
    organizer.tellGroups(organizer.game.famous[plan.cup])
  if not plan.isPlayedHere(season): return
  if today.isOn(seasonStart) and not isKnown:
    if season == organizer.game.firstSeason: organizer.beginInMiddle(plan)
    organizer.beginSeason(plan)
  organizer.judgeGroups(organizer.game.famous[plan.cup], plan.groups)
