## Hold the matches of a day, and tell the player how they ended.

import std/[options, sequtils, sets]
import ../../sim/[games, teams]
import ../../sim/competitions/[competition_ranks, fixtures]
import ../../sim/teams/squads
import ../../ui/[display, match_news, notices]
import ../../world/worlds
import ../competitions/[match_results, organizer]
import arranging, fixtures, match_host

# --- Match day ---
# Hold the matches of a day.
#
# First come those that the player sees something of. While the others are played, their results
# appear one by one. Only when all are over do they count for tables, clubs and players.

type MatchDay* = ref object
  world: World
  display: Display
  host: MatchHost
  organizer: Organizer
  played: seq[Match] ## of today, by their places

template matches(day: MatchDay): seq[Fixture] =
  ## Those of today as they are now.
  day.world.calendar.fixturesOn(day.world.game.today.get)

func isOwn(world: World; match: Fixture): bool =
  ## Does the player see something of it?
  match.isToBeShown or match.teams.anyIt(world.game.isLedByHuman(it))

func hasPlayersOfPerson(world: World; team: ClubId): bool =
  ## Has it players on loan from a club that a person leads?
  for player in world.game.clubs[team].squadPlayers:
    let club = world.game.players[player].club
    if club.isSome and world.game.isLedByHuman(club.get): return true
  false

func canPlayAside(world: World; match: Fixture): bool =
  ## Is it one of which nobody wants to see more than the result?
  not match.isPlayed and not world.isOwn(match) and
    match.teams.allIt(not world.hasPlayersOfPerson(it) and world.game.isPlayed(it))

proc play(day: MatchDay; match: Fixture) =
  ## Play a match from its beginning to its end.
  if day.played.len <= match.place: day.played.setLen(match.place + 1)
  day.played[match.place] = day.host.hold(match)

proc playAnother(day: MatchDay) =
  ## While a match is shown, let the next one that is of interest be played, so that there is a
  ## result to tell from elsewhere.
  for match in day.matches:
    if day.world.canPlayAside(match):
      day.play(match)
      return

proc newMatchDay*(world: World; display: Display; host: MatchHost;
                  organizer: Organizer): MatchDay =
  ## If the matches differ when they are watched, others are played meanwhile.
  result = MatchDay(world: world, display: display, host: host, organizer: organizer)
  let day {.cursor.} = result
  if host.isDifferentWhenWatched: host.playMeanwhile(proc () = day.playAnother)

proc announce(day: MatchDay; match: Fixture; percent: int) =
  ## Show a result, and how many of the matches are over by now.
  let display = day.display
  var names: array[MatchSide, string]
  for side, team in match.teams: names[side] = day.world.game.clubs[team].shortName
  for note in [display.lettering.showResult(names, match.goals),
               display.lettering.showProgress(match.date, percent)]:
    display.addNote(note.page, note.area)

proc playDay*(day: MatchDay) =
  ## Hold all matches of today, and let them count.
  let count = day.matches.len
  for match in day.matches:
    if day.world.isOwn(match): day.play(match)
  for place in 0 ..< count:
    if not day.matches[place].isPlayed: day.play(day.matches[place])
    day.announce(day.matches[place], (place + 1) * 100 div count)
  for match in day.played: day.organizer.settle(day.display, match)
  day.played.setLen(0)
  day.host.forgetDay

# --- Day results ---
# Tell the player about the matches of today, and about the next ones.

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
