## How each league is played: who meets whom, in which round, and on which day.

import std/[options, sequtils]
import ../[bugs, calendar, games, lists]
import ../clubs/neighbors
import ../matches/matches
import famous_competitions

# --- League plans ---
# How each league is played: when, how often its clubs meet, and how many go up and down.

type
  Pause* = object
    ## Days without matches in winter, the last one left out.
    first*, last*: SeasonDay
    isFixed*: bool ## the same dates each year, whatever weekdays they are
  DayChoice* = enum
    ## When the matches of a round are, and where to look for a day if that is taken.
    onRoundDay
    earlyInYear ## a match after New Year is played earlier, one before it rather in January
    offSaturdays ## in January and February on the Friday before, in March on the Sunday after
  TitleRule* = enum
    ## Who is the champion if two have the same points.
    byDifference, byPlayoff
  Matter* = enum
    ## What the places of a league decide besides the title.
    promotions, lostHopes, relegations,
    closing ## the money for each place, and the entry in the history
  LeaguePlan* = object
    division*: FamousCompetition
    country*: Country
    first*, last*: SeasonDay
    meetings*: int = 2 ## of the same two clubs
    goUp*, playToGoUp*, playToStay*, goDown*: int
    pause*: Option[Pause]
    pausing*: seq[FamousCompetition] ## the divisions that have to rest on these days
    dayChoice*: DayChoice
    titleRule*: TitleRule
    leftForLater*: set[Matter]
      ## What is decided on the last day of the season, and not as soon as it is certain.

const
  germanPause = Pause(first: on(10, 12), last: on(9, 2))
  frenchPause = Pause(first: on(20, 12), last: on(9, 1), isFixed: true)
  italianPause = Pause(first: on(24, 12), last: on(3, 1), isFixed: true)
  spanishPause = Pause(first: on(24, 12), last: on(1, 1))
  lowlandPause = Pause(first: on(24, 12), last: on(21, 1))
  plans = [
    LeaguePlan(division: englishPremier, country: england, first: on(16, 8), last: on(9, 5),
               goDown: 3, dayChoice: earlyInYear),
    LeaguePlan(division: englishFirst, country: england, first: on(9, 8), last: on(3, 5),
               goUp: 2, playToGoUp: 4, goDown: 3, dayChoice: earlyInYear),
    LeaguePlan(division: englishSecond, country: england, first: on(9, 8), last: on(3, 5),
               goUp: 2, playToGoUp: 4, goDown: 4, dayChoice: earlyInYear),
    LeaguePlan(division: englishThird, country: england, first: on(9, 8), last: on(3, 5),
               goUp: 3, playToGoUp: 4, goDown: 1, dayChoice: earlyInYear),
    LeaguePlan(division: scottishPremier, country: scotland, first: on(9, 8), last: on(10, 5),
               meetings: 4, playToStay: 1, goDown: 1, dayChoice: earlyInYear),
    LeaguePlan(division: scottishFirst, country: scotland, first: on(9, 8), last: on(10, 5),
               meetings: 4, goUp: 1, playToGoUp: 1, goDown: 2, dayChoice: earlyInYear),
    LeaguePlan(division: scottishSecond, country: scotland, first: on(9, 8), last: on(10, 5),
               meetings: 4, goUp: 2, goDown: 2, dayChoice: earlyInYear),
    LeaguePlan(division: scottishThird, country: scotland, first: on(9, 8), last: on(10, 5),
               meetings: 4, goUp: 2, dayChoice: earlyInYear),
    LeaguePlan(division: germanFirst, country: germany, first: on(12, 8), last: on(18, 5),
               goDown: 3, pause: some(germanPause), pausing: @[germanFirst],
               dayChoice: offSaturdays),
    LeaguePlan(division: germanSecond, country: germany, first: on(12, 8), last: on(18, 5),
               goUp: 3, goDown: 4, pause: some(germanPause), pausing: @[germanSecond]),
    LeaguePlan(division: frenchFirst, country: france, first: on(10, 8), last: on(1, 6),
               goDown: 3, pause: some(frenchPause), pausing: @[frenchFirst],
               dayChoice: offSaturdays),
    LeaguePlan(division: frenchSecond, country: france, first: on(10, 8), last: on(1, 6),
               goUp: 3, goDown: 4, pause: some(frenchPause), pausing: @[frenchSecond]),
    LeaguePlan(division: italianFirst, country: italy, first: on(31, 8), last: on(10, 5),
               goDown: 4, pause: some(italianPause), pausing: @[italianFirst, italianSecond],
               titleRule: byPlayoff),
    LeaguePlan(division: italianSecond, country: italy, first: on(31, 8), last: on(7, 6),
               goUp: 4, goDown: 4),
    LeaguePlan(division: spanishFirst, country: spain, first: on(17, 8), last: on(23, 5),
               goDown: 4, pause: some(spanishPause), pausing: @[spanishFirst, spanishSecond],
               leftForLater: {relegations, closing}),
    LeaguePlan(division: spanishSecond, country: spain, first: on(17, 8), last: on(24, 5),
               goUp: 4, goDown: 4, leftForLater: {promotions, lostHopes, closing}),
    LeaguePlan(division: dutchFirst, country: netherlands, first: on(20, 8), last: on(5, 5),
               playToStay: 2, goDown: 1, pause: some(lowlandPause), pausing: @[dutchFirst]),
    LeaguePlan(division: dutchSecond, country: netherlands, first: on(20, 8), last: on(5, 5),
               goUp: 1, playToGoUp: 6, pause: some(lowlandPause), pausing: @[dutchSecond],
               leftForLater: {lostHopes, relegations, closing}),
    LeaguePlan(division: belgianFirst, country: belgium, first: on(16, 8), last: on(15, 5),
               goDown: 2, pause: some(lowlandPause), pausing: @[belgianFirst],
               dayChoice: offSaturdays,
               leftForLater: {closing}),
    LeaguePlan(division: belgianSecond, country: belgium, first: on(16, 8), last: on(15, 5),
               goUp: 1, playToGoUp: 4, goDown: 2, pause: some(lowlandPause),
               pausing: @[belgianSecond], leftForLater: {lostHopes, relegations, closing}),
    LeaguePlan(division: portugueseFirst, country: portugal, first: on(24, 8), last: on(25, 5),
               goDown: 3, titleRule: byPlayoff),
    LeaguePlan(division: portugueseSecond, country: portugal, first: on(24, 8), last: on(25, 5),
               goUp: 3, goDown: 3)]
  earlySeason = 1997 ## in which the Premier League begins a week before its usual day

func endsEarlyInItaly(season: int): bool = (season - 1994) mod 2 != 0
  ## Every other season is moved, to make room for a World Cup or a European Championship.

func hasPlan*(division: FamousCompetition): bool = plans.anyIt(it.division == division)

func planFor*(division: FamousCompetition; season: int; kept: set[Bug]): LeaguePlan =
  ## How a league is played in the season that begins in a year. With `noFrenchBreak` the second
  ## division of France only keeps the first one from playing in winter. With `fewRelegated` only
  ## one club goes down from the second divisions of Germany and Spain.
  let known = plans.filterIt(it.division == division)
  if known.len == 0: raise newException(KeyError, $division & " is no league")
  result = known[0]
  case division
  of englishPremier:
    if season == earlySeason: result.first = on(9, 8)
  of italianFirst, italianSecond:
    if not season.endsEarlyInItaly:
      result.first = on(2, 9)
      result.last = if division == italianFirst: on(7, 6) else: on(14, 6)
  of frenchSecond:
    if noFrenchBreak in kept: result.pausing = @[frenchFirst]
  of germanSecond, spanishSecond:
    if fewRelegated in kept: result.goDown = 1
  else: discard

# --- League rounds ---
# When the rounds of a league are.

type IsFree = proc (date: Date): bool {.noSideEffect.}
  ## Can a league play on a day?

func isFor(date: Date; isMidweek, onSundays: bool; kept: set[Bug]): bool =
  ## Leagues play on Saturdays and on holidays, or on Sundays, and on Wednesdays if these are too
  ## few.
  if isMidweek: date.weekday == wednesday
  elif onSundays: date.weekday == sunday
  else: date.weekday == saturday or date.isHoliday(forgetsNewYear = noNewYearsDay in kept)

func findRounds*(first, last: Date; wanted: int; onSundays: bool; kept: set[Bug];
                 isFree: IsFree): seq[Date] =
  ## So many days for a league, in order. The day after each one is not free any more.
  for isMidweek in [false, true]:
    var date = first
    while result.len < wanted and date <= last:
      if not date.isChristmas and date.isFor(isMidweek, onSundays, kept) and isFree(date) and
          date.dayBefore notin result: result.add date
      date = date.dayAfter
  if result.len < wanted: raise newException(ValueError, "there are too few days for a league")
  result.sortBySwapping(proc (one, other: Date): bool = one < other)

# --- Round robin ---
# Who plays whom in which round, if every team is to meet all others.
#
# Teams are only numbers here, from 1 on. All but the last one go around in a circle; the last one
# meets each in turn. If the number of teams is odd, there is no last one, and its opponent rests.

type
  Meeting = object
    opponent: int
    isAtHome: bool
  Turn* = object
    ## How far somebody is in going through all matches: first all rounds, then all of them again
    ## with the other teams at home.
    isReturn*: bool
    round*, team*: int

func countPlaces*(teams: int): int = teams + teams mod 2
  ## The teams with the one that is not there if their number is odd.

func findMeeting(team, round, places: int): Meeting =
  ## Whom a team meets in a round.
  let others = places - 1
  if team == places:
    for other in 1 .. others:
      if findMeeting(other, round, places).opponent == places:
        return Meeting(opponent: other, isAtHome: other > places div 2)
  var other = (round - team + 2 * others + 1) mod others + 1
  if other == team: Meeting(opponent: places, isAtHome: team <= places div 2)
  else: Meeting(opponent: other, isAtHome: (team + other) mod 2 == (if team < other: 1 else: 0))

func findNextMatch*(turn: var Turn; teams: int): array[MatchSide, int] =
  ## Go on to the next match. The teams in it are counted from 0.
  let places = teams.countPlaces
  result = [0, 0]
  while true:
    inc turn.team
    if turn.team > places:
      turn.team = 1
      inc turn.round
      if turn.round > places - 1:
        turn.round = 1
        turn.isReturn = not turn.isReturn
    if turn.round == 0 or turn.team > teams: continue
    let meeting = findMeeting(turn.team, turn.round, places)
    if meeting.isAtHome and meeting.opponent <= teams:
      result = [turn.team - 1, meeting.opponent - 1]
      if turn.isReturn: swap(result[homeSide], result[awaySide])
      return

func listMatches*(teams, meetings: int): seq[array[MatchSide, int]] =
  ## All matches in the order of the rounds, if the teams meet so often.
  var turn: Turn
  result = @[]
  for _ in 1 .. meetings * teams * (teams - 1) div 2: result.add turn.findNextMatch(teams)

# --- Neighbors apart ---
# Which number each team of a division gets in the schedule.

func keepNeighborsApart*(game: Game; teams: seq[ClubId]): seq[ClubId] =
  ## The teams in an order in which those from the same place are half of the table away from each
  ## other. In the schedule, one of two such teams is always away when the other is at home.
  let half = (teams.len + 1) div 2
  var places = newSeq[Option[ClubId]](teams.len)
  var pairs = 0
  func hasPlace(team: ClubId): bool = some(team) in places
  for i, team in teams:
    for other in teams[i + 1 .. ^1]:
      if pairs < half and not team.hasPlace and not other.hasPlace and
          game.isNeighbor(team, other):
        places[pairs] = some(team)
        places[half + pairs] = some(other)
        inc pairs
  for team in teams:
    if not team.hasPlace: places[places.find(none(ClubId))] = some(team)
  places.mapIt(it.get)
