## Hold a match of today: let the fans in, name both teams, let them play, show how it ended, and
## let it count.

import std/options
import ../sim/[chosen_teams, contests, course, foreigners, match_plans, match_ratings, obstacles,
               shirt_colors, team_sheets, team_spirit]
import ../ui/[display, team_sheet]
import backstage, tactics

type
  DayPart* = enum
    ## The parts of a match day. When a game was closed during one, it goes on at its beginning.
    letFansIn
    nameHomeByComputer, nameAwayByComputer ## those of computer managers come first
    nameHomeByPerson, nameAwayByPerson
    watchTeams, playThrough, showResult, letItCount
  MatchDay* = ref object of RootObj
    ## How matches are held, and what other rules have to do with them.
    display*: Display
    backstage*: Backstage
    callsLateCupTied*: bool ## Is a player who was signed too late said to be cup tied?
    pagesChangeLuck*: bool ## Do pages take their random numbers from the match?

const endTitle = "Full Time"

method begin*(day: MatchDay; contest: var Contest; step: DayPart) {.base, gcsafe.} = discard
  ## The match goes on with this part. If the game is saved meanwhile it begins there again.

method letIn*(day: MatchDay; contest: var Contest) {.base, gcsafe.} = discard
  ## Let the crowd come and pay, and give both teams enough players.

method handOver*(day: MatchDay; contest: var Contest) {.base, gcsafe.} = discard
  ## Let pages see the match as it stands.

method takeBack*(day: MatchDay; contest: var Contest) {.base, gcsafe.} = discard
  ## Get to know what pages have changed.

method settle*(day: MatchDay; contest: var Contest) {.base, gcsafe.} = discard
  ## Let the match count for everybody.

method readGame*(day: MatchDay; contest: Contest; team: ClubId): Game {.base, gcsafe.} =
  ## What pages about a team need of the game, if they do not change the match.
  day.backstage.readGame(team)

template share(day: MatchDay; contest: var Contest; work: untyped) =
  ## Do something on pages that see and change the match.
  let luck = contest.random
  day.handOver(contest)
  work
  day.takeBack(contest)
  if not day.pagesChangeLuck: contest.random = luck

proc tellOfGuests(day: MatchDay; contest: var Contest; side: MatchSide) =
  ## A person hears of it if this team has named players of theirs, and may want to see the report.
  let guests = contest.findGuests(side)
  if not guests.hasAny or contest.match.showing != notShown: return
  let game = day.readGame(contest, contest.team(side).club.get)
  let question = contest.describeGuests(game, side, guests)
  var wantsReport = false
  day.share(contest): wantsReport = day.display.confirm(question)
  if wantsReport: contest.match.showing = onlyReport

proc nameByComputer(day: MatchDay; contest: var Contest; side: MatchSide): bool =
  ## Name the team of a computer manager. Returns false if it has too few players.
  if contest.isLedByHuman(side): return true
  if not contest.nameTeam(side, contest.findWish(side, beforeMatch)): return false
  day.tellOfGuests(contest, side)
  contest.prepare(side)
  true

proc countForeigners(game: Game; team: ClubId; lastShirt: int): int =
  result = 0
  for shirt in 1 .. lastShirt:
    let wearer = game.clubs[team].shirts[shirt].wearer
    if wearer.isSome and game.isForeigner(game.players[wearer.get], team): inc result

func describeObstacles(day: MatchDay; contest: Contest; game: Game; side: MatchSide): seq[Message] =
  ## Everybody who was named but cannot play.
  result = @[]
  for shirt in 1 .. contest.lastShirt:
    let wearer = contest.clubOf(side).shirts[shirt].wearer
    if wearer.isNone: continue
    let obstacle = contest.findObstacle(side, wearer.get)
    if obstacle.isSome:
      result.add contest.describeObstacle(game, side, shirt, obstacle.get,
                                          saysTooLate = not day.callsLateCupTied)

func judgeTeam(day: MatchDay; contest: Contest; game: Game;
               side: MatchSide): tuple[canPlay: bool, faults: seq[Message]] =
  ## Can the match begin with the team as it was named, and what is wrong with it?
  let team = contest.team(side).club.get
  let competition {.cursor.} = contest.game.competitions[contest.match.competition.get]
  result.faults = day.describeObstacles(contest, game, side)
  result.canPlay = result.faults.len == 0
  let named = contest.countNamed(side)
  if named < contest.lastShirt:
    result.faults.add contest.describeCount(game, team, named)
    if named < fewestPlayers: result.canPlay = false
  let foreigners = game.countForeigners(team, contest.lastShirt)
  if foreigners > competition.foreigners:
    result.faults.add contest.describeForeigners(game, team, foreigners)
    result.canPlay = false

proc nameByPerson(day: MatchDay; contest: var Contest; side: MatchSide) =
  ## Let a person name their team, on its own page, until they are content with one that can play.
  if not contest.isLedByHuman(side): return
  let team = contest.team(side).club.get
  while true:
    day.share(contest): day.backstage.open(squadOf, team)
    let game = day.readGame(contest, team)
    let (canPlay, faults) = day.judgeTeam(contest, game, side)
    day.share(contest):
      for fault in faults: day.display.tell(fault)
    if not canPlay: continue
    let captain = contest.ensureCaptain(side, mustBeChosen = true)
    var isContent = false
    day.share(contest):
      if captain.isSome: day.display.tell(captainNews(team, game.players[captain.get]))
      isContent = day.display.confirm(lastQuestion(team))
    if isContent: break
  contest.prepare(side)

proc watchTeams(day: MatchDay; contest: var Contest) =
  ## Show both teams to somebody who only watches.
  day.share(contest):
    for side in MatchSide:
      day.display.showTactics(day.backstage,
                              TacticsRequest(team: contest.team(side).club.get, side: side))

proc playThrough(contest: var Contest) =
  ## Play the match. Afterwards both teams are again as they were named.
  let named = [contest.clubOf(homeSide), contest.clubOf(awaySide)]
  contest.playMatch
  for side in MatchSide: contest.clubOf(side).takeLineup(named[ord(side)])
  contest.rateEverybody(isFinal = true)

proc holdMatch*(day: MatchDay; contest: var Contest; first = letFansIn): bool =
  ## Hold a match from this part on. Returns false if a team cannot play, and the result is made up.
  for step in first .. high(DayPart):
    day.begin(contest, step)
    case step
    of letFansIn:
      contest.chooseColors
      day.letIn(contest)
    of nameHomeByComputer, nameAwayByComputer:
      if not day.nameByComputer(contest, MatchSide(ord(step) - ord(nameHomeByComputer))):
        contest.makeUpResult
        return false
    of nameHomeByPerson: day.nameByPerson(contest, homeSide)
    of nameAwayByPerson:
      day.nameByPerson(contest, awaySide)
      contest.judgeEfforts
    of watchTeams:
      if contest.match.showing == wholeMatch and not contest.hasPerson: day.watchTeams(contest)
    of playThrough: contest.playThrough
    of showResult:
      if contest.hasPerson or contest.match.showing != notShown:
        day.share(contest): day.backstage.openCurrentReport(endTitle)
    of letItCount: day.settle(contest)
  true
