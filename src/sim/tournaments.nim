## The World Cup and the European Championship, with their qualifiers: when they are played, how
## many teams there are, and who meets whom where.

import std/options
import clubs, cup_plans, four_years

export cup_plans, four_years

type
  Drift* = enum
    ## How matches that hardly anybody looks at spread over the days before the one that is planned.
    always, everySecond
  QualifierPlan* = object
    ## Countries of Europe play in groups for two seasons.
    cup*, finals*: FamousCompetition
    drawnIn*: FourYears ## on the first of February
    seasons*: array[2, FourYears]
    replaced*: array[2, FamousCompetition] ## They are forgotten when the first season begins.
    groups*: GroupPlan
    hasHolder*: bool ## The holder comes to the finals without them, as the host does.
    rounds*: seq[PlannedRound]
    firstOfLater*: int ## the first round of the second season
    drift*: Drift
  VenueMatch* = tuple[group: char, first, second, ground: int]
    ## Two places in a group, counted from 1, and one of the grounds of the host, counted from 0.
  KnockoutMatch* = tuple[round, ground: int]
  Knockout* = object
    ## Matches after the groups that are drawn on the same day.
    firstRound*: int
    matches*: seq[KnockoutMatch]
    thirdPlace*: Option[KnockoutMatch] ## between those who have lost the semi-finals
    makesLosers*: bool ## These are the semi-finals before such a match.
  Guests* = object
    ## Teams of a continent without qualifiers.
    places*: int
    of1998*, of2002*: seq[string] ## who comes for certain; chance looks for the others
  FinalsPlan* = object
    cup*, qualifiers*: FamousCompetition
    lastBefore*: FamousCompetition ## when this is over it is known who comes
    season*: FourYears
    groups*: GroupPlan
    guests*: array[Continent, Guests]
    hostGroup*: int ## in which the host is first
    holderGroup*: Option[int] ## the same for the holder, if it comes without qualifiers
    rounds*: seq[PlannedRound]
    groupMatches*: seq[seq[VenueMatch]] ## for each round
    order*: seq[GroupSeat] ## Each plays the next one there after the groups.
    knockouts*: seq[Knockout]
  PlayoffsPlan* = object
    ## Those who were second in their groups play for the last places.
    cup*, qualifiers*, finals*: FamousCompetition
    season*: FourYears

func internationalDay*(day, month: int): PlannedRound =
  ## A day for matches between countries that are not in a tournament.
  planned(noStage, day, month, noDecider, 0, singleMatch, onNeutralGround)

func seat(group: char, line: int): GroupSeat =
  GroupSeat(group: ord(group) - ord('A'), line: line - 1)

func atHost(stage: RoundStage; day, month: int; afterDraw: AfterDraw; limit: int): PlannedRound =
  planned(stage, day, month, afterDraw, limit, singleMatch, inHostCountry)

func finalsGroups(): GroupPlan =
  ## The two best of four go on.
  GroupPlan(size: 4, matches: 3, through: 2, draw: byStrength)

func daysInRow(stage: RoundStage; first, last, month: int; afterDraw: AfterDraw; limit: int;
               without: set[0 .. 31] = {}): seq[PlannedRound] =
  ## A round on each day.
  result = @[]
  for day in first .. last:
    if day notin without: result.add atHost(stage, day, month, afterDraw, limit)

const
  autumnAndSpring = @[internationalDay(10, 9), internationalDay(11, 10), internationalDay(15, 11),
                      internationalDay(24, 3), internationalDay(24, 4), internationalDay(1, 6),
                      internationalDay(8, 6)]
  autumn = autumnAndSpring[0 .. 2]
  roundsOf1997* = @[internationalDay(20, 8)] & autumnAndSpring & autumn ## of the known qualifiers

  worldCupQualifierPlan* = QualifierPlan(
    cup: worldCupQualifiers, finals: worldCup, drawnIn: withEuropeanChampionship,
    seasons: [afterEuropeanChampionship, withWorldCup],
    replaced: [europeanQualifiers, europeanChampionship],
    groups: GroupPlan(size: 6, matches: 10, through: 2, draw: byStrength, seconds: bestGoesOn,
                      secondsCounted: 1),
    hasHolder: true, rounds: autumnAndSpring & autumn, firstOfLater: 7,
    drift: always)

  europeanQualifierPlan* = QualifierPlan(
    cup: europeanQualifiers, finals: europeanChampionship, drawnIn: withWorldCup,
    seasons: [afterWorldCup, withEuropeanChampionship],
    replaced: [worldCupQualifiers, worldCup],
    groups: GroupPlan(size: 6, matches: 10, through: 1, draw: byStrength, seconds: worstGoOut,
                      secondsCounted: 3),
    rounds: autumnAndSpring & autumn, firstOfLater: 7, drift: everySecond)

  worldCupPlayoffPlan* = PlayoffsPlan(
    cup: worldCupPlayoffs, qualifiers: worldCupQualifiers, finals: worldCup, season: withWorldCup)

  worldCupPlan* = FinalsPlan(
    cup: worldCup, qualifiers: worldCupQualifiers, lastBefore: worldCupPlayoffs,
    season: withWorldCup, groups: finalsGroups(),
    guests: [
      africa: Guests(places: 5, of1998: @["Morocco", "Nigeria", "South Africa", "Tunisia",
                                          "Cameroon"]),
      asia: Guests(places: 3, of1998: @["Saudi Arabia", "Japan"], of2002: @["South Korea"]),
      northAmerica: Guests(places: 3, of1998: @["USA", "Mexico", "Jamaica"]),
      europe: Guests(), oceania: Guests(places: 1),
      southAmerica: Guests(places: 4, of1998: @["Paraguay", "Argentina", "Colombia", "Chile"]),
      defunct: Guests()],
    hostGroup: 1, holderGroup: some(0),
    rounds: daysInRow(firstPhase, 9, 25, 6, noDecider, 17) &
      daysInRow(secondPhase, 27, 30, 6, suddenDeath, 21) &
      daysInRow(quarterFinal, 2, 3, 7, suddenDeath, 23) &
      daysInRow(semiFinal, 6, 7, 7, suddenDeath, 25) &
      @[atHost(thirdPlacePlayoff, 10, 7, suddenDeath, 0), atHost(final, 11, 7, suddenDeath, 0)],
    groupMatches: @[
      @[('A', 1, 2, 0), ('A', 3, 4, 9)],
      @[('B', 1, 2, 8), ('B', 3, 4, 6)],
      @[('C', 1, 2, 5), ('C', 3, 4, 1), ('D', 1, 2, 9)],
      @[('E', 1, 2, 0), ('E', 3, 4, 3), ('D', 3, 4, 4)],
      @[('H', 1, 2, 5), ('F', 1, 2, 7), ('H', 3, 4, 8)],
      @[('F', 3, 4, 2), ('G', 1, 2, 3), ('G', 3, 4, 1)],
      @[('A', 1, 3, 6), ('A', 2, 4, 4)],
      @[('B', 1, 3, 7), ('B', 2, 4, 9)],
      @[('C', 1, 3, 0), ('C', 2, 4, 8)],
      @[('D', 1, 3, 2), ('D', 2, 4, 8)],
      @[('E', 1, 3, 1), ('E', 2, 4, 6), ('H', 1, 3, 4)],
      @[('H', 2, 4, 2), ('F', 1, 3, 5), ('F', 2, 4, 3)],
      @[('G', 1, 3, 9), ('G', 2, 4, 8)],
      @[('B', 1, 4, 0), ('A', 1, 4, 7), ('A', 2, 3, 1), ('B', 2, 3, 4)],
      @[('D', 1, 4, 5), ('C', 1, 4, 3), ('C', 2, 3, 9), ('D', 2, 3, 8)],
      @[('F', 1, 4, 2), ('E', 1, 4, 9), ('E', 2, 3, 4), ('F', 2, 3, 7)],
      @[('H', 1, 4, 0), ('G', 1, 4, 5), ('G', 2, 3, 3), ('H', 2, 3, 6)]],
    order: @[seat('A', 1), seat('H', 2), seat('B', 1), seat('G', 2), seat('C', 1), seat('F', 2),
             seat('D', 1), seat('E', 2), seat('E', 1), seat('D', 2), seat('F', 1), seat('C', 2),
             seat('G', 1), seat('B', 2), seat('H', 1), seat('A', 2)],
    knockouts: @[
      Knockout(firstRound: 17, matches: @[(17, 2), (17, 1), (18, 0), (18, 5), (19, 9), (19, 8),
                                          (20, 7), (20, 6)]),
      Knockout(firstRound: 21, matches: @[(21, 0), (21, 4), (22, 3), (22, 1)]),
      Knockout(firstRound: 23, matches: @[(23, 1), (24, 0)], makesLosers: true),
      Knockout(firstRound: 25, matches: @[(26, 0)], thirdPlace: some((25, 2)))])

  europeanChampionshipPlan* = FinalsPlan(
    cup: europeanChampionship, qualifiers: europeanQualifiers, lastBefore: europeanQualifiers,
    season: withEuropeanChampionship, groups: finalsGroups(),
    hostGroup: 0,
    rounds: daysInRow(firstPhase, 8, 19, 6, noDecider, 10, without = {12, 17}) &
      daysInRow(quarterFinal, 22, 23, 6, suddenDeath, 12) &
      @[atHost(semiFinal, 26, 6, suddenDeath, 13), atHost(final, 30, 6, suddenDeath, 0)],
    groupMatches: @[
      @[('A', 1, 2, 0)],
      @[('B', 1, 2, 1), ('C', 1, 2, 2), ('D', 1, 2, 3)],
      @[('A', 3, 4, 4), ('B', 3, 4, 5)],
      @[('C', 3, 4, 6), ('D', 3, 4, 7)],
      @[('A', 2, 3, 4), ('B', 2, 3, 5)],
      @[('C', 2, 3, 6), ('D', 2, 3, 7)],
      @[('A', 4, 1, 0), ('B', 4, 1, 1)],
      @[('C', 4, 1, 2), ('D', 4, 1, 3)],
      @[('A', 4, 2, 4), ('B', 4, 2, 5), ('A', 3, 1, 0), ('B', 3, 1, 1)],
      @[('C', 4, 2, 6), ('D', 4, 2, 7), ('C', 3, 1, 2), ('D', 3, 1, 3)]],
    order: @[seat('B', 1), seat('A', 2), seat('B', 2), seat('A', 1), seat('C', 1), seat('D', 2),
             seat('C', 2), seat('D', 1)],
    knockouts: @[
      Knockout(firstRound: 10, matches: @[(10, 0), (10, 3), (11, 1), (11, 2)]),
      Knockout(firstRound: 12, matches: @[(12, 0), (12, 1)]),
      Knockout(firstRound: 13, matches: @[(13, 0)])])

func hostOf*(year: int; isWorldCup: bool): string =
  ## The country that holds a tournament from 2002 on. The original has a list up to 2026, which
  ## begins again after that.
  const
    yearsBetween = 4
    worldCups = (first: 2002, hosts: ["Japan", "England", "Argentina", "Germany", "Brazil", "Spain",
                                      "Mexico"])
    europeanChampionships = (first: 2004, hosts: ["Italy", "Spain", "Norway", "Greece", "France",
                                                  "Portugal"])
  if isWorldCup: worldCups.hosts[(year - worldCups.first) div yearsBetween mod worldCups.hosts.len]
  else:
    let number = (year - europeanChampionships.first) div yearsBetween
    europeanChampionships.hosts[number mod europeanChampionships.hosts.len]

func playoffRounds*(year: int): seq[PlannedRound] =
  ## Two matches in autumn, in 1997 two weeks earlier than later.
  let days = if year == 1997: [on(1, 11), on(15, 11)] else: [on(29, 11), on(13, 12)]
  @[planned(final, days[0].day, days[0].month, noDecider, 1, firstLeg, onNeutralGround),
    planned(final, days[1].day, days[1].month, awayGoalsAndExtraTime, 0, secondLeg,
            onNeutralGround)]

func listCertain*(guests: Guests; year: int): seq[string] =
  ## Who comes for certain if it is decided in this year.
  case year
  of 1997 .. 1998: guests.of1998
  of 2001 .. 2002: guests.of2002
  else: @[]

func matchesOf*(plan: QualifierPlan; season: FourYears): Slice[int] =
  ## The rounds that are played in one of the two seasons.
  if season == plan.seasons[0]: 0 ..< plan.firstOfLater else: plan.firstOfLater .. plan.rounds.high

func findKnockout*(plan: FinalsPlan; round: int): int =
  ## The number of the matches that a round belongs to, or -1 for the groups.
  result = -1
  for i, knockout in plan.knockouts:
    if round >= knockout.firstRound: result = i
