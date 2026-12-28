## Hold a match of today: let the fans in, name both teams, let them play, show how it ended, and
## let it count.
##
## The match has the game of the world for itself, and gives it back for as long as somebody else
## does something, such as a page.

import std/[hashes, options, sequtils, tables]
import ../../io/comments_file
import ../../sim/teams
import ../../sim/competitions/fixtures
import ../../sim/matches/[contests, course, match_plans, match_ratings, shirt_colors, team_spirit]
import ../../sim/teams/[chosen_teams, squads, team_sheets]
import ../../ui/[display, ground_photos, team_sheet]
import ../../world/[bookkeeping, guests, match_in_progress, match_traces, worlds]
import ../teams/team_pages
import ../doors
import match_report, match_show, match_sounds, named_team, tactics, world_stage

type
  MatchHost* = ref object
    world: World
    display: Display
    pages: TeamPages
    doors: Doors
    stage: WorldStage
    show: MatchShow
    mistakes: set[OldMistake]
    callsLateCupTied: bool ## Is a player who was signed too late said to be cup tied?
    before: Table[PlayerId, Standing] ## of everybody in the squads of today
  Standing = object
    ## What a player was in the team before the matches of the day.
    isUnavailable: bool
    matchShirt: int

const
  notYet = -1
  endTitle = "Full Time"

proc newMatchHost*(world: World; display: Display; pages: TeamPages; doors: Doors;
                   lines: seq[CommentLine] = @[]; mistakes: set[OldMistake] = {};
                   callsLateCupTied = false; leavesTraces = false): MatchHost =
  ## The `lines` are what can be said about a match that somebody watches.
  let show = MatchShow(display: display, pages: pages, lines: lines,
                       leavesTraces: leavesTraces)
  MatchHost(world: world, doors: doors, stage: world.newWorldStage(show), show: show,
            mistakes: mistakes, display: display, pages: pages,
            callsLateCupTied: callsLateCupTied)

proc differWhenWatched*(host: MatchHost) =
  ## Let matches go another way when somebody watches them, as the original's do.
  host.show.changesMatch = true

proc playMeanwhile*(host: MatchHost; playNext: proc () {.gcsafe.}) = host.show.playNext = playNext
  ## Another match of today can be played like this while comments of one are read.

proc useOldSpeeds*(host: MatchHost) = host.show.hasOldSpeeds = true
  ## Let matches that somebody watches go as fast as the original's, for tests beside those.

proc useComments*(host: MatchHost; lines: seq[CommentLine]) = host.show.lines = lines
  ## These can be said about a match from now on.

proc useSounds*(host: MatchHost; sounds: MatchSounds) = host.show.sounds = sounds
  ## They go with a match that somebody watches.

func isDifferentWhenWatched*(host: MatchHost): bool = host.show.changesMatch

template share(host: MatchHost; contest: var Contest; work: untyped) =
  ## Do something on pages that see and change the match.
  let luck = contest.random
  host.world.takeBack(contest)
  work
  host.world.lend(contest)
  if not host.isDifferentWhenWatched: contest.random = luck

# What a player was before the match:

proc note(host: MatchHost; game: Game; id: PlayerId) =
  if host.world.isGuest(id): return
  template player: untyped = game.players[id]
  host.before[id] = Standing(isUnavailable: player.isUnavailable, matchShirt: player.matchShirt)

proc noteStandings(host: MatchHost; contest: Contest) =
  ## Remember what the naming of the teams changes, and what is of no interest after the match.
  ## Some belong to two teams that play today, and are looked at again only if they have a shirt
  ## now. That may be from an earlier match, and its wearer may have left since then. Shirts that
  ## this match has no use for do not count.
  for side in MatchSide:
    for id in contest.clubOf(side).squadPlayers:
      if id notin host.before: host.note(contest.game, id)
    for shirt in 1 .. contest.lastShirt:
      let wearer = contest.clubOf(side).shirts[shirt].wearer
      if wearer.isSome: host.note(contest.game, wearer.get)

proc bringBackStandings(host: MatchHost; contest: var Contest) =
  ## Those who have a shirt are again what they were. Guests were nothing.
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let wearer = contest.clubOf(side).shirts[shirt].wearer
      if wearer.isNone: continue
      let standing = host.before.getOrDefault(wearer.get)
      template player: untyped = contest.game.players[wearer.get]
      (player.isUnavailable, player.matchShirt) = (standing.isUnavailable, standing.matchShirt)

proc forgetDay*(host: MatchHost) = host.before.clear
  ## The matches of today are over.

# What happens:

proc letIn(host: MatchHost; contest: var Contest) =
  ## Let the crowd come and pay, and give both teams enough players.
  let world = host.world
  world.fillGround(contest)
  world.takeBack(contest)
  for team in world.current.match.teams: world.fillUpForMatch(team.club.get)
  world.lend(contest)
  host.noteStandings(contest)

proc tellOfGuests(host: MatchHost; contest: var Contest; side: MatchSide) =
  ## A person hears of it if this team has named players of theirs, and may want to see the report.
  let guests = contest.findGuests(side)
  if not guests.hasAny or contest.match.showing != notShown: return
  let question = contest.describeGuests(side, guests)
  var wantsReport = false
  host.share(contest): wantsReport = host.display.confirm(question)
  if wantsReport: contest.match.showing = onlyReport

proc nameByComputer(host: MatchHost; contest: var Contest; side: MatchSide): bool =
  ## Name the team of a computer manager. Returns false if it has too few players.
  if contest.isLedByHuman(side): return true
  if not contest.nameTeam(side, contest.findWish(side, beforeMatch)): return false
  host.tellOfGuests(contest, side)
  contest.prepare(side)
  true

proc isContent(host: MatchHost; contest: var Contest; side: MatchSide): bool =
  ## Tell a person what is wrong with their team. If it can play, ask whether it shall.
  let team = contest.team(side).club.get
  let (canPlay, faults) = contest.judgeTeam(side, saysTooLate = not host.callsLateCupTied)
  host.share(contest):
    for fault in faults: host.display.tell(fault)
  if not canPlay: return false
  let captain = contest.ensureCaptain(side, mustBeChosen = true)
  let news = if captain.isNone: none(Message)
             else: some(captainNews(team, contest.game.players[captain.get]))
  host.share(contest):
    if news.isSome: host.display.tell(news.get)
    result = host.display.confirm(lastQuestion(team))

proc nameByPerson(host: MatchHost; contest: var Contest; side: MatchSide) =
  ## Let a person name their team, on its own page, until they are content with one that can play.
  if not contest.isLedByHuman(side): return
  while true:
    host.share(contest): host.doors.openSquad(host.world.current.match.teams[side].club.get)
    if host.isContent(contest, side): break
  contest.prepare(side)

proc watchTeams(host: MatchHost; contest: var Contest) =
  ## Show both teams to somebody who only watches.
  host.share(contest):
    for side in MatchSide:
      let team = host.world.current.match.teams[side].club.get
      host.pages.showTactics(TacticsRequest(team: team, side: side))

proc playThrough(contest: var Contest) =
  ## Play the match. Afterwards both teams are again as they were named.
  let named = [contest.clubOf(homeSide), contest.clubOf(awaySide)]
  contest.playMatch
  for side in MatchSide: contest.clubOf(side).takeLineup(named[ord(side)])
  contest.rateEverybody(isFinal = true)

proc letCount(host: MatchHost; contest: var Contest) =
  ## Let the match count for everybody.
  let world = host.world
  world.settle(contest)
  world.sitOut(contest)
  world.takeBack(contest)
  for team in world.current.match.teams: world.sendGuestsAway(team.club.get)
  world.lend(contest)

proc holdMatch(host: MatchHost; contest: var Contest): bool =
  ## Returns false if a team cannot play, and the result is made up.
  contest.chooseColors
  host.letIn(contest)
  for side in MatchSide:
    if not host.nameByComputer(contest, side):
      contest.makeUpResult
      return false
  for side in MatchSide: host.nameByPerson(contest, side)
  contest.judgeEfforts
  if contest.match.showing == wholeMatch and not contest.hasPerson: host.watchTeams(contest)
  contest.playThrough
  host.show.sounds.endMatch
  if contest.hasPerson or contest.match.showing != notShown:
    host.share(contest): host.pages.showMatch(endTitle)
  host.letCount(contest)
  true

proc setUp(host: MatchHost; contest: var Contest; fixture: Fixture) =
  ## Begin with nothing but what the calendar says of a match.
  let world = host.world
  world.weigh(contest)
  if contest.match.rules.isSecondLeg:
    let goals = contest.game.findFirstLeg(fixture, world.fixturesOn)
    for side in MatchSide: contest.team(side).firstLegGoals = goals[side]
  for side in MatchSide: contest.clubOf(side).matchPhase = beforeMatch

func toMatch(world: World; fixture: Fixture): Match =
  result = Match(competition: some(fixture.competition), round: fixture.round,
                 rules: world.game.round(fixture.competition, fixture.round),
                 venue: fixture.ground, showing: if fixture.isToBeShown: wholeMatch else: notShown)
  result.teams[homeSide].score = Score(halfTime: notYet, fullTime: notYet, extraTime: notYet,
                                       shootout: notYet)
  for side, team in result.teams.mpairs: team.club = some(fixture.teams[side])

proc play(host: MatchHost; fixture: Fixture) =
  let world = host.world
  var hasReport = false
  world.withContest(host.stage, host.mistakes, contest):
    host.setUp(contest, fixture)
    hasReport = host.holdMatch(contest)
    for side in MatchSide: contest.clubOf(side).matchPhase = noMatch
    host.bringBackStandings(contest)
  # After a match that could not be held, the original keeps the guests until the main menu opens.
  for team in fixture.teams: world.sendGuestsAway(team)
  world.noteResult(fixture, hasReport)

proc hold*(host: MatchHost; fixture: Fixture): Match =
  ## Hold a match of today, and return how it ended. Another one can be going on meanwhile.
  let world = host.world
  let before = world.current
  world.current = CurrentMatch(match: world.toMatch(fixture))
  let isWatched = fixture.isToBeShown or
    fixture.teams.anyIt(world.game.isLedByHuman(it))
  if isWatched:
    host.doors.playOnPhoto(@(world.game.clubs[fixture.ground].groundPhotos), proc () =
      host.play(fixture))
  else: host.play(fixture)
  result = world.current.match
  world.current = before
