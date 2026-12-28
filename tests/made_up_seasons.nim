## Whole seasons of competitions in a world and in the original, with results that chance makes up:
## who meets whom and when, what follows from each result, and what people hear of it.

import std/[options, sequtils]
import known_runs, other_seasons, world_days
import host/[computer, live_fixtures, live_match, processor]
import offices/[competition_office, competitions_today, day_results, league_days, league_ends,
                match_results, own_prizes]
import original_saves/[addresses, original_memory]
import sim/[days_ahead, football_year, playoffs, results]
import sim/games except Player
import world/bookkeeping
import world/worlds except Player

type MadeUpSeason* = ref object
  days*: WorldDays
  competitions*: CompetitionOffice
  chance: Random ## how matches end
  hasTies: bool ## Do all clubs in some leagues have the same points in the end?
  pagesRead*: int ## that people were shown

const
  listWeekdays = 0x3506C'u32 ## of a year from today on
  playTodayAt = 0x31EE0'u32
  settleAt = 0x2401C'u32
  orderTablesAt = 0x6A028'u32
  showResultsAt = 0x44414'u32
  tellNextMatchesAt = 0x43874'u32
  lastSteps = [(country: belgium, listing: 0xB9BD0'u32), (netherlands, 0xB7180'u32),
                (spain, 0xB465C'u32)]
  daysBetween = 40 ## comparisons of the games
  mostGoals = 4

proc newMadeUpSeason*(path: string; seed: int; hasTies = false;
                      prepare: proc (memory: OriginalMemory)): MadeUpSeason =
  ## Go on from a snapshot.
  let days = newWorldDays(path, prepare)
  let doors = days.newPhotoDoors
  let competitions = days.world.newCompetitionOffice(days.display, doors)
  competitions.letsBannedHolderPlay = true
  competitions.mixesUpHosts = true
  doors.connectPrizes(days.display, competitions)
  MadeUpSeason(days: days, competitions: competitions, chance: Random(state: uint32(seed)),
               hasTies: hasTies)

proc newMadeUpSeason*(path: string; season, seed: int; hasTies = false;
                      prepare: proc (memory: OriginalMemory)): MadeUpSeason =
  ## Begin with the first day of a season, for which a snapshot of another year will do.
  result = newMadeUpSeason(path, seed, hasTies, proc (memory: OriginalMemory) =
    memory.beginSeason(season)
    memory.prepare)
  for computer in [result.days.hosted, result.days.screen]:
    discard computer.call(listWeekdays, {eax: 0})

template game(season: MadeUpSeason): untyped = season.days.world.game

proc compare(season: MadeUpSeason; what: string; hosted, own: proc () {.gcsafe.}) =
  ## Let both do something, and read all pages.
  season.pagesRead += season.days.doStep(what & " on " & $season.game.today.get, hosted, own)

proc compare(season: MadeUpSeason; what: string; listing: Address; own: proc () {.gcsafe.};
             registers: seq[(Register, int)] = @[]) =
  let computer = season.days.hosted
  season.compare(what, proc () = discard computer.call(listing, registers), own)

func endsInTies(season: MadeUpSeason; competition: CompetitionId): bool =
  ## Is it a league with matches between two that cannot be told apart? By chance they are rare.
  season.hasTies and deciderPlans.anyIt(season.game.famous[it.league] == competition)

proc makeUpGoals(season: MadeUpSeason; match: var Match) =
  for team in match.teams.mitems: team.goals = season.chance.below(mostGoals)
  if season.endsInTies(match.competition.get): # The home team always wins.
    template goals(side: MatchSide): untyped = match.teams[side].goals
    homeSide.goals = max(homeSide.goals, awaySide.goals + 1)

proc decide(season: MadeUpSeason; match: var Match) =
  ## Find a winner in some way, if there has to be one.
  const sharedOf = 5 ## draws that nothing decides, so that the teams share a trophy
  if match.isLevel and season.game.findConsequence(match) in {winsPlayoff, winsTie, winsCup} and
      season.chance.below(sharedOf) > 0:
    match.decision = season.chance.pick(homeByAwayGoals .. awayByPenalties)

proc makeUpMatch(season: MadeUpSeason; fixture: Fixture): Match =
  ## A match as it is when it is over. Only what others make of it matters here.
  const (mostStanding, mostShots) = (200, 12)
  result = Match(competition: some(fixture.competition), round: fixture.round,
                 rules: season.game.round(fixture.competition, fixture.round),
                 venue: fixture.ground)
  for side, team in result.teams.mpairs:
    team.club = some(fixture.teams[side])
    team.importance = 1 + season.chance.below(mostImportance)
    team.standing = season.chance.below(mostStanding)
    team.shotsOnTarget = season.chance.below(mostShots)
    team.shotsOffTarget = season.chance.below(mostShots)
    team.corners = season.chance.below(mostShots)
  if result.rules.isSecondLeg:
    let goals = season.game.findFirstLeg(fixture, season.days.world.fixturesOn)
    for side, team in result.teams.mpairs: team.firstLegGoals = goals[side]
  season.makeUpGoals(result)
  season.decide(result)

proc writeDown(season: MadeUpSeason; fixture: Fixture; match: Match) =
  ## Put a result into both calendars.
  var played = fixture
  (played.isPlayed, played.decision) = (true, match.decision)
  for side, team in match.teams: played.goals[side] = team.goals
  season.days.world.calendar.change(played)
  if not isAlone(): season.days.hosted.memory.storeResult(played)

proc settleMatches(season: MadeUpSeason) =
  ## Let the results of today count, one after the other.
  let (days, competitions) = (season.days, season.competitions)
  let fixtures = days.world.calendar.fixturesOn(season.game.today.get)
  if fixtures.len == 0: return
  const isForTableOnly = false ## and not for the teams
  var matches: seq[Match]
  for fixture in fixtures: matches.add season.makeUpMatch(fixture)
  for i, fixture in fixtures: season.writeDown(fixture, matches[i])
  season.compare("results", hosted = proc () =
    for match in matches:
      days.hosted.memory.writeMatch(match)
      discard days.hosted.call(settleAt, {eax: ord(isForTableOnly)}),
    own = proc () =
      for match in matches: competitions.settle(days.display, match))

proc goOn(season: MadeUpSeason) =
  let (display, competitions) = (season.days.display, season.competitions)
  season.compare("the competitions", playTodayAt, proc () = competitions.playToday(display))

proc orderTables(season: MadeUpSeason) =
  let (display, competitions) = (season.days.display, season.competitions)
  season.compare("the tables", orderTablesAt, proc () = competitions.orderTables(display))

proc playDay(season: MadeUpSeason) =
  ## What a day has for competitions, after they have gone on in the morning.
  let (display, competitions) = (season.days.display, season.competitions)
  let today = season.game.today.get
  season.compare("the next matches", tellNextMatchesAt,
                 proc () = competitions.fixtures.tellNextMatches(display))
  season.settleMatches
  season.orderTables
  season.compare("the results", showResultsAt,
                 proc () = competitions.fixtures.showResults(display),
                 @[(eax, today.day), (edx, today.month), (ebx, today.year - firstYear)])

proc isLastDay(season: MadeUpSeason): bool =
  ## Does the season end today? The morning finds that out.
  let today = season.game.today.get
  let outlook = Outlook(
    hasMatches: season.game.hasSeasonMatchLeft(today, season.days.world.fixturesOn))
  YearDay(today: today, lastTurn: today).planDay(outlook).endsSeason

proc finishLeagues(season: MadeUpSeason) =
  ## What some leagues only settle when everything has been played.
  let (display, competitions) = (season.days.display, season.competitions)
  for ending in lastSteps:
    if not season.game.leagues[ending.country].isPlayed: continue
    let country = ending.country
    season.compare("the end in " & $country, ending.listing, proc () =
      case country
      of belgium: competitions.finishBelgium(display)
      of netherlands: competitions.finishNetherlands(display)
      else: competitions.finishSpain(display))

proc playOn*(season: MadeUpSeason) =
  ## Let days go by until the season is over, with all that its last day decides.
  var number = 0
  while true:
    inc number
    season.goOn
    if season.isLastDay: break
    season.playDay
    let today = season.game.today.get
    if number mod daysBetween == 0: season.days.compareWorlds("after " & $today)
    season.days.goTo(today.dayAfter)
  season.finishLeagues
  season.days.compareWorlds("the end of the season")
  season.days.close

proc settleTables*(season: MadeUpSeason) =
  ## Let tables that chance has filled in be the last ones: all that leagues do about them.
  season.orderTables
  season.goOn
  season.finishLeagues
  season.days.compareWorlds("the end of the leagues")
  season.days.close
