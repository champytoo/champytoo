## Hold a match of today: name both teams, let them play, show it, and let the world know.

import std/[hashes, options, sequtils, tables]
import ../../io/comments_file
import ../../sim/[bugs, teams]
import ../../sim/competitions/fixtures
import ../../sim/matches/[contests, course, match_plans, match_ratings, team_sheets, team_spirit]
import ../../sim/players/[habits, health, profiles]
import ../../sim/teams/[availability, selection, squads]
import ../../ui/[comments, display, languages, pictures, team_sheet]
import ../../world/[bookkeeping, guests, match_traces, player_facts, worlds]
import ../doors
import ../teams/team_pages
import match_report, match_show, match_sounds, tactics

export bugs

# --- Named team ---
# Can a match begin with the team that a person has named, and what is wrong with it?

iterator wearers(contest: Contest; side: MatchSide): tuple[shirt: int; player: PlayerId] =
  ## Everybody with a shirt that this match has a use for.
  for shirt in 1 .. contest.lastShirt:
    let wearer = contest.clubOf(side).shirts[shirt].wearer
    if wearer.isSome: yield (shirt, wearer.get)

func describeObstacles(contest: Contest; side: MatchSide; saysTooLate: bool): seq[Message] =
  ## Everybody who was named but cannot play.
  result = @[]
  for shirt, player in contest.wearers(side):
    let obstacle = contest.findObstacle(side, player)
    if obstacle.isSome:
      result.add contest.describeObstacle(side, shirt, obstacle.get, saysTooLate)

func countForeigners(contest: Contest; side: MatchSide): int =
  let team = contest.team(side).club.get
  result = 0
  for _, player in contest.wearers(side):
    if contest.game.isForeigner(contest.game.players[player], team): inc result

func judgeTeam*(contest: Contest; side: MatchSide; saysTooLate = true;
                saysHow = false): tuple[canPlay: bool; faults: seq[Message]] =
  ## The original says of whoever was signed too late that he is cup tied. It does not say how to
  ## name a team either.
  let competition {.cursor.} = contest.game.competitions[contest.match.competition.get]
  result.faults = contest.describeObstacles(side, saysTooLate)
  result.canPlay = result.faults.len == 0
  let named = contest.countNamed(side)
  if named < contest.lastShirt:
    result.faults.add contest.describeCount(side, named, saysHow)
    if named < fewestPlayers: result.canPlay = false
  let foreigners = contest.countForeigners(side)
  if foreigners > competition.foreigners:
    result.faults.add contest.describeForeigners(side, foreigners)
    result.canPlay = false

# --- World stage ---
# A match of ChampyToo while it is played: the page about it, and what the world knows about those
# who play.
#
# The match has borrowed the game of the world. Whatever looks at the world or changes it, such as
# the pages, needs the game back for as long as that takes, so it is in a `share`.

type WorldStage = ref object of Stage
  world: World
  show: MatchShow

func newWorldStage*(world: World; show: MatchShow): WorldStage =
  WorldStage(world: world, show: show)

template share(stage: WorldStage; contest: var Contest; work: untyped) =
  ## Do something with the match as it stands now, and go on as that has left it. If the player
  ## leaves meanwhile, the world keeps its game.
  stage.world.takeBack(contest)
  work
  stage.world.lend(contest)

# What is shown:

proc reportBetweenMatches(stage: WorldStage; contest: var Contest; event: Event) =
  ## Say what happens with the luck of the match itself, so that it goes another way when somebody
  ## watches. Other matches can be played while something is said.
  if event.isByNobody: return
  var luck = contest.random
  stage.show.beginReport(event)
  let taker = contest.nameTaker(event)
  stage.share(contest): stage.show.say(contest.match, taker, luck)
  let comment = contest.commentOn(event, luck)
  stage.share(contest): stage.show.say(contest.match, comment, luck)
  stage.show.endReport(event)
  contest.random = luck

method report*(stage: WorldStage; contest: var Contest; event: Event) =
  var luck = contest.random # the comments have their own, so that the match stays as it is
  if stage.show.changesMatch: stage.reportBetweenMatches(contest, event)
  else: stage.show.report(contest, event, luck)

method beginPart*(stage: WorldStage; contest: var Contest) =
  if contest.match.period == firstHalf:
    stage.show.sounds.beginMatch(contest) # which needs the clubs, so before the world has the game
  stage.share(contest): stage.show.beginPart(contest.match, contest.random)

method beginPlay*(stage: WorldStage; contest: var Contest) = stage.show.beginPlay(contest.match)

method beginPassage*(stage: WorldStage; contest: var Contest; isSetPiece: bool) =
  stage.show.beginPassage(isSetPiece)

method notePressure*(stage: WorldStage; contest: var Contest; side: MatchSide) =
  stage.show.notePressure(contest.match, side)

method beginMinute*(stage: WorldStage; contest: var Contest) = stage.show.beginMinute(contest.match)

method noteIncident*(stage: WorldStage; contest: var Contest) =
  stage.share(contest): stage.show.noteIncident

method wait*(stage: WorldStage; contest: var Contest; passage: int) =
  stage.share(contest): stage.show.wait(contest.match, passage)

method takeBreak*(stage: WorldStage; contest: var Contest) =
  stage.share(contest): stage.show.takeBreak(contest.match)

method askForChange*(stage: WorldStage; contest: var Contest; side: MatchSide) =
  stage.share(contest): stage.show.askForChange(side)

method askForPenaltyTakers*(stage: WorldStage; contest: var Contest; side: MatchSide) =
  stage.share(contest): stage.show.askForPenaltyTakers(contest.match, side)

method beginShootout*(stage: WorldStage; contest: var Contest) =
  stage.share(contest): stage.show.beginShootout

# What the world knows:

method isWithCountry*(stage: WorldStage; contest: Contest; player: PlayerId): bool =
  stage.world.isAwayWithCountry(contest.game, player)

method findCupBar*(stage: WorldStage; contest: Contest; side: MatchSide;
                   player: PlayerId): Option[Notice] =
  stage.world.findCupBar(contest.game, player, contest.team(side).club.get,
                         contest.match.competition.get)

method notePlace*(stage: WorldStage; contest: var Contest; player: PlayerId; place: int) =
  var habits = Habits(places: contest.game.players[player].lastPlaces)
  habits.notePlace(place)
  contest.game.players[player].lastPlaces = habits.places
  if not stage.world.isGuest(player): stage.world.playerAnnals[player].habits.places = habits.places

method injure*(stage: WorldStage; contest: var Contest; player: PlayerId; isHead: bool) =
  ## Chance can make him change places with anybody in the world, who is looked for there.
  let game = new Game # as `look` cannot keep a `var`
  game[] = move contest.game
  let others = Others(count: stage.world.playerAnnals.len,
                      look: proc (id: PlayerId): Profile = game[].profile(id))
  var injured = game.players[player]
  let accident = Accident(area: if isHead: upperHalf else: lowerHalf, isInMatch: true)
  let exchange = game[].injure(player, injured, accident, others, contest.random)
  game.players[player] = injured
  if exchange.isSome: game.players[exchange.get.player].ability = exchange.get.ability
  contest.game = move game[]

# --- Match host ---
# Hold a match of today: let the fans in, name both teams, let them play, show how it ended, and
# let it count.
#
# The match has the game of the world for itself, and gives it back for as long as somebody else
# does something, such as a page.

type
  MatchHost* = ref object
    pages: TeamPages
    stage: WorldStage
    show: MatchShow
    before: Table[PlayerId, Standing] ## of everybody in the squads of today
    saysHow*: bool ## Does whoever names nobody hear how that is done?
  Standing = object
    ## What a player was in the team before the matches of the day.
    isUnavailable: bool
    matchShirt: int

const notYet = -1

proc newMatchHost*(pages: TeamPages; lines: seq[CommentLine] = @[];
                   leavesTraces = false): MatchHost =
  ## The `lines` are what can be said about a match that somebody watches. With `leavesTraces`
  ## something of each comment stays on the page, as in the original.
  let show = MatchShow(display: pages.display, pages: pages, lines: lines,
                       leavesTraces: leavesTraces)
  MatchHost(pages: pages, stage: pages.world.newWorldStage(show), show: show)

template world(host: MatchHost): World = host.pages.world

template display(host: MatchHost): Display = host.pages.display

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
  ## now. That may be from an earlier match, and its wearer may have left since then.
  for side in MatchSide:
    for id in contest.clubOf(side).squadPlayers:
      if id notin host.before: host.note(contest.game, id)
    for _, id in contest.wearers(side): host.note(contest.game, id)

proc bringBackStandings(host: MatchHost; contest: var Contest) =
  ## Those who have a shirt are again what they were. Guests were nothing.
  for side in MatchSide:
    for _, id in contest.wearers(side):
      let standing = host.before.getOrDefault(id)
      template player: untyped = contest.game.players[id]
      (player.isUnavailable, player.matchShirt) = (standing.isUnavailable, standing.matchShirt)

proc forgetDay*(host: MatchHost) = host.before.clear
  ## The matches of today are over.

# What happens:

proc letIn(host: MatchHost; contest: var Contest) =
  ## Let the crowd come and pay, and give both teams enough players.
  let world = host.world
  world.fillGround(contest, host.pages.kept)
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

proc hasEnough(host: MatchHost; contest: var Contest; side: MatchSide): bool =
  ## Can a person name a team at all? The original asks for one again and again, also if too few can
  ## play. It has only a rule for teams of the computer that are too small.
  if not contest.isLedByHuman(side): return true
  let count = contest.countAvailable(side)
  result = count >= fewestPlayers
  if not result:
    host.share(contest):
      host.display.tell(describeCancellation(contest.team(side).club.get, count))

proc isContent(host: MatchHost; contest: var Contest; side: MatchSide): bool =
  ## Tell a person what is wrong with their team. If it can play, ask whether it shall.
  let team = contest.team(side).club.get
  let (canPlay, faults) = contest.judgeTeam(side,
    saysTooLate = lateSigningsCupTied notin host.pages.kept, saysHow = host.saysHow)
  host.share(contest):
    for fault in faults: host.display.tell(fault)
  if not canPlay: return false
  let captain = contest.ensureCaptain(side, mustBeChosen = true)
  let news = if captain.isNone: none(Message)
             else: some(captainNews(team, contest.game.players[captain.get]))
  host.share(contest):
    if news.isSome: host.display.tell(news.get)
    host.pages.warnOfEmptyGoal(side)
    result = host.display.confirm(lastQuestion(team))

proc nameByPerson(host: MatchHost; contest: var Contest; side: MatchSide) =
  ## Let a person name their team, on its own page, until they are content with one that can play.
  if not contest.isLedByHuman(side): return
  while true:
    host.share(contest): host.pages.doors.openSquad(host.world.current.match.teams[side].club.get)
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
  ## Returns false if a team has too few players, and the result is made up.
  contest.chooseColors
  host.letIn(contest)
  for side in MatchSide:
    if not host.nameByComputer(contest, side) or not host.hasEnough(contest, side):
      contest.makeUpResult
      return false
  for side in MatchSide: host.nameByPerson(contest, side)
  contest.judgeEfforts
  if contest.match.showing == wholeMatch and not contest.hasPerson: host.watchTeams(contest)
  try: contest.playThrough
  finally: host.show.sounds.fallSilent # also when the player quits meanwhile
  if contest.hasPerson or contest.match.showing != notShown:
    host.share(contest): host.pages.showMatch(tr"Full Time")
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

func isOwn*(world: World; fixture: Fixture): bool =
  ## Does the player see something of this match?
  fixture.isToBeShown or fixture.teams.anyIt(world.game.isLedByHuman(it))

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
  world.withContest(host.stage, host.pages.kept, contest):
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
  if world.isOwn(fixture):
    host.pages.doors.playOnPhoto(@(world.game.clubs[fixture.ground].groundPhotos), proc () =
      host.play(fixture))
  else: host.play(fixture)
  result = world.current.match
  world.current = before
