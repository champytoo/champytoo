## How each league is played: when, how often its clubs meet, and how many go up and down.

import std/[options, sequtils]
import ../[bugs, games, season_days]
import famous_competitions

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
               goUp: 3, goDown: 1, pause: some(germanPause), pausing: @[germanSecond]),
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
               goUp: 4, goDown: 1, leftForLater: {promotions, lostHopes, closing}),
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

func planFor*(division: FamousCompetition; season: int; kept: set[Bug]): LeaguePlan =
  ## How a league is played in the season that begins in a year. With `noFrenchBreak` the second
  ## division of France only keeps the first one from playing in winter.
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
  else: discard
