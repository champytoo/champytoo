## What a match asks of its world, and what else it changes there: who is away with his country, who
## may not play in a cup, and what an injury does.

import std/[options, os, sequtils]
import known_runs, quick_watcher, states, suites, visits, world_days
import host/[computer, hosted_world, processor]
import play/doors
import play/matches/[match_show, world_stage]
import play/teams/team_pages
import sim/named_values
import sim/matches/[contests, course]
import sim/teams/[availability, team_sheets]
import world/match_in_progress
import world/worlds except Player
from io/comments_file import readComments
from io/official_files import commentaryFile
from player import close, computer, gameFolder

type Known = object
  ## What is known of players.
  away: seq[PlayerId]
  bars: seq[Option[Notice]]

const
  march = seasonFolder / "1998-03"
  dayAway = 23 ## of that month, when many countries play soon
  blows = 6000
  (isAwayAt, findCupBarAt, injureAt) = (0x67D98'u32, 0x67B28'u32, 0x65420'u32)
  playerStep = 7 ## who is asked about

proc playWithoutTakers(contest: var Contest) {.gcsafe.} =
  ## Nobody is chosen for corners and free kicks. The original then takes the wearer of a shirt 0,
  ## whom there is not, and can crash when it tells of him.
  contest.random = Random(state: 1)
  contest.match.showing = wholeMatch
  for side in MatchSide:
    contest.prepare(side)
    template club: untyped = contest.clubOf(side)
    (club.corners, club.freeKicks) = (0, 0)
  contest.playMatch

proc watchWithoutTakers(): QuickWatcher =
  let player = restore(inMatch)
  let world = player.computer.readWorld
  world.current = player.computer.readCurrentMatch
  player.close
  result = newQuickWatcher()
  let show = MatchShow(display: result, pages: world.newTeamPages(result, newDoors()),
                       lines: readFile(gameFolder / commentaryFile).readComments)
  world.withContest(world.newWorldStage(show), {}, contest): contest.playWithoutTakers

func hitInTurn(match: Match; blow: int): tuple[player: PlayerId, isHead: bool] =
  ## Who is hurt next.
  let team = match.teams[homeSide.after(blow mod 2)]
  (team.appearances[blow mod lineupSize + 1].wearer.get, blow mod 3 == 0)

proc addGuests(visit: TeamVisit) =
  ## Let another team have players who are made up for it. They are in no exchange. The original
  ## lists such teams by their numbers, so it is one behind the others.
  let last = visit.world.filledTeams.mapIt(int(it)).foldl(max(a, b), 0)
  for team in visit.game.clubs.ids:
    let size = visit.game.clubs[team].squadSize
    if int(team) > last and size in 1 .. lineupSize: visit.fillUp(team)
    if visit.world.guests.len > 0: return

proc hurtMany(): int =
  ## Hurt somebody again and again: so often that some never recover, and others take their places.
  ## Returns how many of those there are.
  let visit = newTeamVisit(inMatch)
  visit.addGuests
  check visit.world.guests.len > 0
  let (days, world, match) = (visit.days, visit.world, visit.world.current.match)
  let before = world.game.players
  days.doStep("many injuries", proc () =
    for blow in 1 .. blows:
      let (player, isHead) = match.hitInTurn(blow)
      days.hosted.call(injureAt, {eax: int(player), edx: ord(isHead), ebx: -1, ecx: ord(true)}),
    proc () =
      world.withContest(world.newWorldStage(MatchShow()), {}, contest):
        for blow in 1 .. blows:
          let (player, isHead) = match.hitInTurn(blow)
          contest.stage.injure(contest, player, isHead))
  visit.compareGames("many injuries")
  result = 0
  for id, player in world.game.players:
    if player.ability != before[id].ability: inc result
  visit.close

proc askAboutAll(world: World; members: seq[PlayerId]; cups: seq[CompetitionId]): Known =
  ## What the stage knows of these, as if each played for his club in every cup.
  var known = Known()
  world.withContest(world.newWorldStage(MatchShow()), {}, contest):
    for player in members:
      if contest.stage.isWithCountry(contest, player): known.away.add player
      contest.team(homeSide).club = contest.game.players[player].club
      for cup in cups:
        contest.match.competition = some(cup)
        known.bars.add contest.stage.findCupBar(contest, homeSide, player)
  known

proc askAboutAll(computer: Computer; clubs: seq[ClubId]; members: seq[PlayerId];
                 cups: seq[CompetitionId]): Known =
  ## The same in the original.
  const bars = [none(Notice), some(cupTied), some(justMoved)]
  result = Known()
  for place, player in members:
    if (computer.call(isAwayAt, {eax: int(player)}) and 0xFF) != 0: result.away.add player
    for cup in cups:
      result.bars.add bars[computer.call(findCupBarAt, {
        eax: int(player), edx: int(clubs[place]), ebx: int(cup)}) and 0xFF]

proc compareKnowledge() =
  let days = newWorldDays(march)
  days.goTo(dayAway)
  let world = days.world
  let members = world.game.players.ids.toSeq.filterIt(
    world.game.players[it].club.isSome and int(it) mod playerStep == 0)
  let clubs = members.mapIt(world.game.players[it].club.get)
  let cups = world.game.competitions.ids.toSeq.filterIt(
    world.game.competitions[it].kind in {european, domesticCup})
  let (hosted, own) = (new Known, new Known)
  days.doStep("what is known", proc () = hosted[] = days.hosted.askAboutAll(clubs, members, cups),
              proc () = own[] = world.askAboutAll(members, cups))
  if not isAlone():
    check hosted[].away == own[].away
    check hosted[].bars == own[].bars
  note($own[].away & $own[].bars)
  check own[].away.len > 150
  check own[].bars.count(some(cupTied)) > 15
  days.close

suite "a match in its world":
  test "tells who takes corners when nobody was chosen for them":
    let watcher = watchWithoutTakers()
    check watcher.hasRead("takes the corner kick") or watcher.hasRead("Corner to be taken by")

  comparedTest "hurts players for as long, and lets others take the places of who never recovers":
    check hurtMany() > 3

  comparedTest "knows who is with his country, and who is cup-tied or came too late":
    if fileExists(march): compareKnowledge() else: skip()
