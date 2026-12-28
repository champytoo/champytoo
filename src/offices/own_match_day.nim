## A match of a world from the naming of the teams to its report. The match has the game of the
## world for itself, and gives it back for as long as somebody else does something, such as a page.

import std/[hashes, options, sequtils, tables]
import ../io/comments_file
import ../mode/[backstage, match_day, match_show]
import ../sim/[contests, fixtures, squads, teams]
import ../ui/[display, ground_photos]
import ../world/[bookkeeping, guests, match_in_progress, match_traces, worlds]
import doors, own_stage

type
  OwnMatchDay* = ref object of MatchDay
    world: World
    doors: Doors
    stage: OwnStage
    show: MatchShow
    mistakes: set[OldMistake]
    before: Table[PlayerId, Standing] ## of everybody in the squads of today
  Standing = object
    ## What a player was in the team before the matches of the day.
    isUnavailable: bool
    matchShirt: int

const notYet = -1

proc newMatchDay*(world: World; display: Display; backstage: Backstage; doors: Doors;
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
  day.pagesChangeLuck = true

proc useOldSpeeds*(day: OwnMatchDay) = day.show.hasOldSpeeds = true
  ## Let matches that somebody watches go as fast as the original's, for tests beside those.

proc useComments*(day: OwnMatchDay; lines: seq[CommentLine]) = day.show.lines = lines
  ## These can be said about a match from now on.

func isDifferentWhenWatched*(day: OwnMatchDay): bool = day.show.changesMatch

method readGame(day: OwnMatchDay; contest: Contest; team: ClubId): Game = contest.game

method handOver(day: OwnMatchDay; contest: var Contest) = day.world.takeBack(contest)

method takeBack(day: OwnMatchDay; contest: var Contest) = day.world.lend(contest)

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

method letIn(day: OwnMatchDay; contest: var Contest) =
  let world = day.world
  world.fillGround(contest)
  day.handOver(contest)
  for team in world.current.match.teams: world.fillUpForMatch(team.club.get)
  day.takeBack(contest)
  day.noteStandings(contest)

method settle(day: OwnMatchDay; contest: var Contest) =
  let world = day.world
  world.settle(contest)
  world.sitOut(contest)
  day.handOver(contest)
  for team in world.current.match.teams: world.sendGuestsAway(team.club.get)
  day.takeBack(contest)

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
