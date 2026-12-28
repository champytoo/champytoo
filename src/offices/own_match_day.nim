## Hold a match of today: let the fans in, name both teams, let them play, show how it ended, and
## let it count.
##
## The match has the game of the world for itself, and gives it back for as long as somebody else
## does something, such as a page.

import std/[hashes, options, sequtils, tables]
import ../io/comments_file
import ../mode/named_team
import ../sim/[chosen_teams, contests, course, fixtures, match_plans, match_ratings, shirt_colors,
               squads, team_sheets, team_spirit, teams]
import ../ui/[display, ground_photos, team_sheet]
import ../world/[bookkeeping, guests, match_in_progress, match_traces]
import ../world/worlds except Desk
import doors, match_report, match_show, own_backstage, own_stage, tactics

type
  OwnMatchDay* = ref object
    world: World
    display: Display
    backstage: OwnBackstage
    doors: Doors
    stage: OwnStage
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

proc newMatchDay*(world: World; display: Display; backstage: OwnBackstage; doors: Doors;
                  lines: seq[CommentLine] = @[]; mistakes: set[OldMistake] = {};
                  callsLateCupTied = false; leavesTraces = false): OwnMatchDay =
  ## The `lines` are what can be said about a match that somebody watches.
  let show = MatchShow(display: display, backstage: backstage, lines: lines,
                       leavesTraces: leavesTraces)
  OwnMatchDay(world: world, doors: doors, stage: world.newStage(show), show: show,
              mistakes: mistakes, display: display, backstage: backstage,
              callsLateCupTied: callsLateCupTied)

proc differWhenWatched*(day: OwnMatchDay) =
  ## Let matches go another way when somebody watches them, as the original's do.
  day.show.changesMatch = true

proc playMeanwhile*(day: OwnMatchDay; playNext: proc () {.gcsafe.}) = day.show.playNext = playNext
  ## Another match of today can be played like this while comments of one are read.

proc useOldSpeeds*(day: OwnMatchDay) = day.show.hasOldSpeeds = true
  ## Let matches that somebody watches go as fast as the original's, for tests beside those.

proc useComments*(day: OwnMatchDay; lines: seq[CommentLine]) = day.show.lines = lines
  ## These can be said about a match from now on.

func isDifferentWhenWatched*(day: OwnMatchDay): bool = day.show.changesMatch

template share(day: OwnMatchDay; contest: var Contest; work: untyped) =
  ## Do something on pages that see and change the match.
  let luck = contest.random
  day.world.takeBack(contest)
  work
  day.world.lend(contest)
  if not day.isDifferentWhenWatched: contest.random = luck

# What a player was before the match:

proc note(day: OwnMatchDay; game: Game; id: PlayerId) =
  if day.world.isGuest(id): return
  template player: untyped = game.players[id]
  day.before[id] = Standing(isUnavailable: player.isUnavailable, matchShirt: player.matchShirt)

proc noteStandings(day: OwnMatchDay; contest: Contest) =
  ## Remember what the naming of the teams changes, and what is of no interest after the match.
  ## Some belong to two teams that play today, and are looked at again only if they have a shirt
  ## now. That may be from an earlier match, and its wearer may have left since then. Shirts that
  ## this match has no use for do not count.
  for side in MatchSide:
    for id in contest.clubOf(side).squadPlayers:
      if id notin day.before: day.note(contest.game, id)
    for shirt in 1 .. contest.lastShirt:
      let wearer = contest.clubOf(side).shirts[shirt].wearer
      if wearer.isSome: day.note(contest.game, wearer.get)

proc bringBackStandings(day: OwnMatchDay; contest: var Contest) =
  ## Those who have a shirt are again what they were. Guests were nothing.
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let wearer = contest.clubOf(side).shirts[shirt].wearer
      if wearer.isNone: continue
      let standing = day.before.getOrDefault(wearer.get)
      template player: untyped = contest.game.players[wearer.get]
      (player.isUnavailable, player.matchShirt) = (standing.isUnavailable, standing.matchShirt)

proc forgetDay*(day: OwnMatchDay) = day.before.clear
  ## The matches of today are over.

# What happens:

proc letIn(day: OwnMatchDay; contest: var Contest) =
  ## Let the crowd come and pay, and give both teams enough players.
  let world = day.world
  world.fillGround(contest)
  world.takeBack(contest)
  for team in world.current.match.teams: world.fillUpForMatch(team.club.get)
  world.lend(contest)
  day.noteStandings(contest)

proc tellOfGuests(day: OwnMatchDay; contest: var Contest; side: MatchSide) =
  ## A person hears of it if this team has named players of theirs, and may want to see the report.
  let guests = contest.findGuests(side)
  if not guests.hasAny or contest.match.showing != notShown: return
  let question = contest.describeGuests(side, guests)
  var wantsReport = false
  day.share(contest): wantsReport = day.display.confirm(question)
  if wantsReport: contest.match.showing = onlyReport

proc nameByComputer(day: OwnMatchDay; contest: var Contest; side: MatchSide): bool =
  ## Name the team of a computer manager. Returns false if it has too few players.
  if contest.isLedByHuman(side): return true
  if not contest.nameTeam(side, contest.findWish(side, beforeMatch)): return false
  day.tellOfGuests(contest, side)
  contest.prepare(side)
  true

proc isContent(day: OwnMatchDay; contest: var Contest; side: MatchSide): bool =
  ## Tell a person what is wrong with their team. If it can play, ask whether it shall.
  let team = contest.team(side).club.get
  let (canPlay, faults) = contest.judgeTeam(side, saysTooLate = not day.callsLateCupTied)
  day.share(contest):
    for fault in faults: day.display.tell(fault)
  if not canPlay: return false
  let captain = contest.ensureCaptain(side, mustBeChosen = true)
  let news = if captain.isNone: none(Message)
             else: some(captainNews(team, contest.game.players[captain.get]))
  day.share(contest):
    if news.isSome: day.display.tell(news.get)
    result = day.display.confirm(lastQuestion(team))

proc nameByPerson(day: OwnMatchDay; contest: var Contest; side: MatchSide) =
  ## Let a person name their team, on its own page, until they are content with one that can play.
  if not contest.isLedByHuman(side): return
  while true:
    day.share(contest): day.doors.openSquad(day.world.current.match.teams[side].club.get)
    if day.isContent(contest, side): break
  contest.prepare(side)

proc watchTeams(day: OwnMatchDay; contest: var Contest) =
  ## Show both teams to somebody who only watches.
  day.share(contest):
    for side in MatchSide:
      let team = day.world.current.match.teams[side].club.get
      day.backstage.showTactics(TacticsRequest(team: team, side: side))

proc playThrough(contest: var Contest) =
  ## Play the match. Afterwards both teams are again as they were named.
  let named = [contest.clubOf(homeSide), contest.clubOf(awaySide)]
  contest.playMatch
  for side in MatchSide: contest.clubOf(side).takeLineup(named[ord(side)])
  contest.rateEverybody(isFinal = true)

proc letCount(day: OwnMatchDay; contest: var Contest) =
  ## Let the match count for everybody.
  let world = day.world
  world.settle(contest)
  world.sitOut(contest)
  world.takeBack(contest)
  for team in world.current.match.teams: world.sendGuestsAway(team.club.get)
  world.lend(contest)

proc holdMatch(day: OwnMatchDay; contest: var Contest): bool =
  ## Returns false if a team cannot play, and the result is made up.
  contest.chooseColors
  day.letIn(contest)
  for side in MatchSide:
    if not day.nameByComputer(contest, side):
      contest.makeUpResult
      return false
  for side in MatchSide: day.nameByPerson(contest, side)
  contest.judgeEfforts
  if contest.match.showing == wholeMatch and not contest.hasPerson: day.watchTeams(contest)
  contest.playThrough
  if contest.hasPerson or contest.match.showing != notShown:
    day.share(contest): day.backstage.showMatch(endTitle)
  day.letCount(contest)
  true

proc setUp(day: OwnMatchDay; contest: var Contest; fixture: Fixture) =
  ## Begin with nothing but what the calendar says of a match.
  let world = day.world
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

proc play(day: OwnMatchDay; fixture: Fixture) =
  let world = day.world
  var hasReport = false
  world.withContest(day.stage, day.mistakes, contest):
    day.setUp(contest, fixture)
    hasReport = day.holdMatch(contest)
    for side in MatchSide: contest.clubOf(side).matchPhase = noMatch
    day.bringBackStandings(contest)
  # After a match that could not be held, the original keeps the guests until the main menu opens.
  for team in fixture.teams: world.sendGuestsAway(team)
  world.noteResult(fixture, hasReport)

proc hold*(day: OwnMatchDay; fixture: Fixture): Match =
  ## Hold a match of today, and return how it ended. Another one can be going on meanwhile.
  let world = day.world
  let before = world.current
  world.current = CurrentMatch(match: world.toMatch(fixture))
  let isWatched = fixture.isToBeShown or
    fixture.teams.anyIt(world.game.isLedByHuman(it))
  if isWatched:
    day.doors.playOnPhoto(@(world.game.clubs[fixture.ground].groundPhotos), proc () =
      day.play(fixture))
  else: day.play(fixture)
  result = world.current.match
  world.current = before
