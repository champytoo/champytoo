## Matches on a world without the original: the pages say the same as those of a match in the
## original's memory, and all that the match changes is the same. The port plays both, to compare
## what it plays them on; `tcourse` and `twatchedmatch` compare such matches with the original's.

import std/[deques, options, os, sequtils, sets, strutils, sugar, times]
import both_backstages, match_days, states, suites
import host/[computer, match_stage, report_bridge, watched_matches]
import io/comments_file
import mode/match_show
import offices/[own_stage, team_pages]
import original_saves/original_memory
import sim/[availability, contests, course, match_ratings, named_values, obstacles, squads,
            team_sheets]
import ui/[bars, display, letters, match_report, page, tactics]
import world/[match_in_progress, worlds]
from io/game_files import findPath
from player import computer

type
  Change = tuple[goes, comes: int] ## shirts
  Watcher = ref object of Display
    ## Somebody who watches a match, with a clock that goes on by itself, and changes his team when
    ## there is a chance to.
    page: Page
    now: Duration
    pages: seq[string]
    looks: Deque[int] ## what is clicked first on the pages of reports
    changes: Deque[Change]
    glances, waits: int
  Film = ref object
    ## What was seen of a match, and what kept players from it.
    pages: seq[string]
    obstacles: seq[Option[Obstacle]]
    injured, shootouts, substitutions: int
  Member = tuple[player: PlayerId, club: ClubId]
  Known = ref object
    ## What a stage knows of players.
    away: HashSet[PlayerId]
    bars: seq[Option[Notice]]
  Play = proc (contest: var Contest) {.gcsafe.}
  Evening = object
    ## A match, as it is played in both games.
    luck: uint32
    rule: AfterDraw
    isWatched: bool

const
  march = seasonFolder / "1998-03"
  moment = initDuration(milliseconds = 2)
  (speedsUpAt, stopsAt) = (100, 5000) ## looks at the keys
  evenings = [Evening(luck: 5, rule: noDecider, isWatched: true),
              Evening(luck: 35, rule: suddenDeath),
              Evening(luck: 22, rule: extraTimeAndPenalties)]
  blows = 6000
  dayAway = 23 ## of that month, when many countries play soon

proc note(watcher: Watcher; page: Page) =
  watcher.pages.add $page.photo & $page.strokes & $page.targets

method show(watcher: Watcher; page: Page) =
  watcher.page = page
  watcher.note(page)

method change(watcher: Watcher; page: Page) = watcher.note(page)

method isDraggable(watcher: Watcher; number: int): bool =
  for target in watcher.page.targets:
    if target.number == number and target.isDraggable: return true
  false

method ask(watcher: Watcher; ignored: Option[int]): int =
  if watcher.changes.len > 0 and watcher.isDraggable(shirtTarget):
    return shirtTarget + watcher.changes[0].goes - 1
  for target in watcher.page.targets:
    if target.number == doneTarget: return doneTarget
  yesTarget

method askWhereDropped(watcher: Watcher; ranges: DragRanges): Option[int] =
  some(shirtTarget + watcher.changes.popFirst.comes - 1)

method look(watcher: Watcher): Option[int] =
  ## A click now and then, as if the button was let go in between.
  inc watcher.glances
  if watcher.glances mod 2 == 1: none(int)
  elif watcher.looks.len > 0: some(watcher.looks.popFirst)
  else: some(doneTarget)

method pressedKey(watcher: Watcher): Option[char] =
  inc watcher.waits
  if watcher.waits == speedsUpAt: some(' ')
  elif watcher.waits == stopsAt: some('x')
  else: none(char)

method time(watcher: Watcher): Duration =
  watcher.now += moment
  watcher.now

method letPass(watcher: Watcher; time: Duration) = watcher.now += time

method address(watcher: Watcher; message: Message; answers: Answers): Letter =
  Letter(title: message.title, text: message.text, answers: answers)

proc newWatcher(both: Both): Watcher =
  result = Watcher(lettering: both.own.display.lettering)
  result.looks = [ord(incidentsView), ord(statisticsView), tacticsTargets[awaySide],
                  ord(homePlayersView), tacticsTargets[homeSide]].toDeque
  result.changes = [(9, 13), (4, 12), (1, 15)].toDeque

proc hold(contest: var Contest; evening: Evening; film: Film) =
  ## Name everybody anew as they are, look for obstacles, and play.
  contest.random = Random(state: evening.luck)
  contest.match.showing = if evening.isWatched: wholeMatch else: notShown
  contest.match.incidents.setLen(0)
  for side in MatchSide:
    let old = contest.team(side)
    contest.team(side) = MatchTeam(club: old.club, importance: old.importance, colors: old.colors,
                                   fans: old.fans)
    let squad = contest.clubOf(side)
    for player in squad.squadPlayers: film.obstacles.add contest.findObstacle(side, player)
    contest.prepare(side)
  contest.playMatch
  contest.rateEverybody(isFinal = true)
  film.substitutions = contest.team(homeSide).substitutions
  for side in MatchSide:
    contest.clubOf(side).matchPhase = duringMatch # so that the next one can be played
    for player in contest.clubOf(side).squadPlayers:
      if contest.game.players[player].daysInjured > 0: inc film.injured
  if contest.match.period == shootout: inc film.shootouts

proc setRule(both: Both; rule: AfterDraw) =
  ## Let a draw be decided in this way from now on.
  let (world, match) = (both.world, both.world.current.match)
  let competition = match.competition.get
  both.player.computer.memory.setRule(competition, match.round, rule)
  world.current.match.rules.afterDraw = rule
  world.game.competitions[competition].rounds[match.round].afterDraw = rule

proc playHosted(both: Both; watcher: Watcher; play: Play) =
  let computer = both.player.computer
  computer.showReports(watcher)
  both.perform(proc () =
    let stage = computer.newWatched(watcher, kept = {})
    var contest = Contest(stage: stage)
    stage.read(contest)
    stage.readNames(contest)
    contest.play
    stage.write(contest))

proc playOwn(both: Both; watcher: Watcher; play: Play) =
  let path = both.player.computer.disk.game.findPath("eng_mtch.txt").get
  let own = both.own
  own.display = watcher
  own.mistakes = {}
  both.doors.openReport = proc (report: MatchReport) = own.showReport(report)
  let show = MatchShow(display: watcher, backstage: own, lines: readFile(path).readComments,
                       hasOldSpeeds: true)
  both.world.withContest(both.world.newStage(show), {}, contest): contest.play

proc film(both: Both; evening: Evening): array[2, Film] =
  ## Hold a match in both games.
  result = default(array[2, Film])
  for i, play in [playHosted, playOwn]:
    let (film, watcher) = (Film(), both.newWatcher)
    both.play(watcher, proc (contest: var Contest) = contest.hold(evening, film))
    film.pages = watcher.pages
    result[i] = film

proc playWithoutTakers(contest: var Contest) {.gcsafe.} =
  ## Nobody is chosen for corners and free kicks. The original then takes the wearer of a shirt 0,
  ## whom there is not, and can crash when it tells of him.
  contest.random = Random(state: evenings[0].luck)
  contest.match.showing = wholeMatch
  for side in MatchSide:
    contest.prepare(side)
    template club: untyped = contest.clubOf(side)
    (club.corners, club.freeKicks) = (0, 0)
  contest.playMatch

proc addGuests(both: Both) =
  ## Let another team have players who are made up for it. They are in no exchange. The original
  ## lists such teams by their numbers, so it is one behind the others.
  let last = both.world.filledTeams.mapIt(int(it)).max
  for team in both.world.game.clubs.ids:
    let size = both.world.game.clubs[team].squadSize
    if int(team) > last and size in 1 .. lineupSize: both.fillUp(team)
    if both.world.guests.len > 0: return

proc hurtMany(contest: var Contest) {.gcsafe.} =
  ## Hurt somebody again and again: so often that some never recover, and others take their places.
  for blow in 1 .. blows:
    let shirt = blow mod lineupSize + 1
    let player = contest.clubOf(homeSide.after(blow mod 2)).shirts[shirt].wearer.get
    contest.stage.injure(contest, player, isHead = blow mod 3 == 0)

proc askAboutAll(contest: var Contest; members: seq[Member]; competitions: seq[CompetitionId];
                 known: Known) =
  ## What the stage knows of everybody, as if he played for his club in each of these competitions.
  for (player, club) in members:
    contest.team(homeSide).club = some(club)
    if contest.stage.isWithCountry(contest, player): known.away.incl player
    for competition in competitions:
      contest.match.competition = some(competition)
      known.bars.add contest.stage.findCupBar(contest, homeSide, player)

proc askAboutAll(both: Both): array[2, Known] =
  let game = both.world.game
  let members = collect:
    for id, player in game.players:
      if player.club.isSome: (id, player.club.get)
  let competitions = collect:
    for id in game.competitions.ids:
      if game.competitions[id].kind in {european, domesticCup}: id
  result = [Known(), Known()]
  let (hosted, own) = (result[0], result[1])
  both.perform(proc () =
    let computer = both.player.computer
    var contest = Contest(stage: computer.newWatched(both.newWatcher, kept = {}))
    contest.askAboutAll(members, competitions, hosted))
  both.world.withContest(both.world.newStage(MatchShow()), {}, contest):
    contest.askAboutAll(members, competitions, own)

proc findDifference(both: Both; evening: Evening; films: array[2, Film]): string =
  ## What was not the same in the match of an evening, or afterwards.
  if films[0].obstacles != films[1].obstacles: return "obstacles"
  for number, page in films[0].pages:
    if number >= films[1].pages.len: return "the pages end after " & $number
    if page != films[1].pages[number]:
      return "page " & $number & ": " & page & "\nis not\n" & films[1].pages[number]
  if films[0].pages.len != films[1].pages.len: return "there are more pages"
  both.findDifference(inMatch = true)

suite "a match on the port's own stage":
  test "goes and looks the same as in the original's memory":
    let both = newBoth(restore(inMatch), inMatch = true)
    var pages, injured, shootouts, substitutions: int
    for evening in evenings:
      both.setRule(evening.rule)
      let films = both.film(evening)
      check both.findDifference(evening, films) == ""
      pages += films[1].pages.len
      injured += films[1].injured
      shootouts += films[1].shootouts
      substitutions += films[1].substitutions
    check pages > 1000
    check injured > 0
    check shootouts > 0
    check substitutions > 3
    both.close

  test "tells who takes corners when nobody was chosen for them":
    let both = newBoth(restore(inMatch), inMatch = true)
    let watcher = both.newWatcher
    both.playOwn(watcher, playWithoutTakers)
    check watcher.pages.countIt("takes the corner kick" in it or "Corner to be taken by" in it) > 0
    both.close

  test "hurts players for as long, and lets others take the places of those who never recover":
    let both = newBoth(restore(inMatch), inMatch = true)
    both.addGuests
    check both.world.guests.len > 0
    let before = both.world.game.players
    both.playHosted(both.newWatcher, hurtMany)
    both.playOwn(both.newWatcher, hurtMany)
    check both.findDifference(inMatch = true) == ""
    var changed: int
    for id, player in both.world.game.players:
      if player.ability != before[id].ability: inc changed
    check changed > 3
    both.close

  test "knows who is with his country, and who is cup-tied or came too late":
    if not fileExists(march): skip()
    else:
      let both = newBoth(restoreFrom(march))
      both.player.computer.memory.write(dayAt, uint8(dayAway))
      both.world.game.today.get.day = dayAway
      let known = both.askAboutAll
      check known[0].away == known[1].away
      check known[0].bars == known[1].bars
      check known[1].away.len > 1000
      check known[1].bars.count(some(cupTied)) > 100
      both.close
