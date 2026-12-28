## Tell the player about the matches of today, and about the next ones.

import std/[options, sets]
import ../../sim/teams
import ../../sim/competitions/competition_ranks
import ../../ui/[display, match_news]
import day_fixtures, match_planner

const
  knownAhead = 8 ## days; a match that is so near needs no announcement
  farthest = 50 ## days
  cupsForAll = {worldCup, europeanChampionship} ## whose matches everybody wants to see

func concernsPlayer(game: Game; fixture: Fixture): bool =
  ## Is it a match of somebody who plays, or one that they want to see?
  for team in fixture.teams:
    if game.isLedByHuman(team) or game.isNational(team) and game.isPlayed(team): return true
  fixture.isToBeShown

proc hasPlayerInRound(planner: MatchPlanner; competition: CompetitionId): bool =
  ## Is a team of somebody who plays still in the competition?
  for team in planner.listOwnTeams:
    if planner.isInRound(team, competition): return true
  false

proc isTalkedAbout(planner: MatchPlanner; fixture: Fixture): bool =
  ## Do people talk about the result?
  let (id, number) = (fixture.competition, fixture.round)
  if not fixture.isPlayed: return false
  if planner.game.round(id, number).isSemiFinal or planner.game.isFinal(id, number): return true
  for competition in cupsForAll:
    if id == planner.game.famous[competition]: return true
  planner.hasPlayerInRound(id)

proc showResults*(planner: MatchPlanner; display: Display) =
  ## Show the matches of today that matter to somebody who plays: first those of their own teams,
  ## then all others. No page comes twice.
  let today = planner.game.today.get
  let count = planner.sortDay(today).len
  var seen: HashSet[ClubId]
  for isOwn in [true, false]:
    for place in 0 ..< count:
      let fixture = planner.fixturesOn(today, none(ClubId))[place]
      if fixture.teams[homeSide] in seen: continue
      if (if isOwn: planner.game.concernsPlayer(fixture) else: planner.isTalkedAbout(fixture)):
        planner.showDay(display, DayWish(date: today, team: some(fixture.teams[homeSide])), seen)

proc tellNextMatches*(planner: MatchPlanner; display: Display) =
  ## Tell everybody who plays when the next match of their team is, unless it is soon.
  let today = planner.game.today.get
  for team in planner.listOwnTeams:
    let search = FixtureSearch(club: some(team))
    let found = search.findNext(today, forward, some(farthest), planner.game, planner.fixturesOn)
    if found.fixture.isNone or found.days <= knownAhead or found.fixture.get.isAnnounced: continue
    var fixture = found.fixture.get
    let news = planner.game.tellNextMatch(team, fixture)
    display.tell(Message(team: team, title: news.title, text: news.text))
    fixture.isAnnounced = true
    planner.world.calendar.change(fixture)
