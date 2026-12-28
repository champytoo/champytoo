## The naming of the teams on a match day in a world, against the original's.

import std/[options, os, sets, strutils, tables]
import host/[computer, live_game, live_match, processor]
import original_saves/[fixture_reader, original_memory]
import play/[doors, game_parts]
import play/days/[football_year, world_year]
import io/[comments_file, official_files]
import sim/[bugs, lists]
import sim/competitions/eligibility
import sim/matches/shirt_colors
import sim/teams/[lineups, squads, team_sheets]
import sim/matches/contests except Player
import ui/wording
import known_runs, lucky_display, match_days, match_years, pairs, quick_watcher, states, suites,
    walks, watched_days, world_days
import world/calendars
import world/worlds except Player
from host/hosted_world import readWorld
from player import close, computer, controlNumbers, doneControl, gameFolder, has, newFolder
from world/game_store import newGameStore

const
  chooseColorsAt = 0x5A990'u32
  (england, algeria) = (ClubId(755), ClubId(5))
  noControl = 0
  colorStep = 7 ## of all combinations
  (seasonMonth, resultDay, seenMatch) = ("1997-11", 4, 2)
  (guestMonth, guestDay) = ("1998-02", 28) ## when Barcelona does not play

type Trouble = proc (game: var Game; opponent: ClubId) {.nimcall, gcsafe.}
  ## Something that is wrong with a team.

proc nameTeam(game: var Game; count: int) =
  ## Name the first players of the squad for as many shirts.
  template club: untyped = game.clubs[arsenal]
  club.continent = none(Continent)
  club.nation = some(england)
  club.emptyShirts
  club.takeFormation(0)
  for shirt in 1 .. count:
    club.shirts[shirt].wearer = club.squad[shirt - 1]
    template player: untyped = game.players[club.squad[shirt - 1].get]
    player.nation = some(england)
    player.daysInjured = 0
    player.hasWorkPermit = true
    player.bans.reset
    player.isOnLoan = false
    player.club = some(arsenal)

proc nobody(game: var Game; opponent: ClubId) = game.nameTeam(0)

proc tooFew(game: var Game; opponent: ClubId) = game.nameTeam(fewestPlayers - 1)

proc notAll(game: var Game; opponent: ClubId) =
  ## Enough to play, but some shirts are free. Nobody has made anybody captain.
  game.nameTeam(fewestPlayers)
  game.clubs[arsenal].isCaptainChosen = false

proc manyCannotPlay(game: var Game; opponent: ClubId) =
  ## Everything about players themselves that can keep them from the match.
  game.nameTeam(13)
  template wearer(shirt: int): untyped = game.players[game.clubs[arsenal].shirts[shirt].wearer.get]
  (wearer(1).isOnLoan, wearer(1).loanClub) = (true, some(opponent))
  wearer(2).daysInjured = 12
  wearer(3).hasWorkPermit = false
  wearer(4).bans[domesticBan] = Ban(matches: 1)
  wearer(5).bans[domesticBan] = Ban(matches: 3)
  (wearer(6).isOnLoan, wearer(6).loanClub, wearer(6).club) = (true, some(arsenal), some(opponent))
  wearer(13).daysInjured = 3

proc likeCountry(game: var Game; opponent: ClubId) =
  ## The club is a national team, and everybody plays for his own club today.
  game.nameTeam(12)
  game.clubs[arsenal].continent = some(europe)

proc tooForeign(game: var Game; opponent: ClubId) =
  ## Everybody can play, but there is one more from far away than the league allows.
  game.nameTeam(13)
  let allowed = game.competitions[game.clubs[arsenal].division.get].foreigners
  for shirt in 1 .. allowed + 1:
    game.players[game.clubs[arsenal].shirts[shirt].wearer.get].nation = some(algeria)

const troubles: array[6, Trouble] = [nobody, tooFew, likeCountry, manyCannotPlay, tooForeign,
                                     notAll]

proc cause(days: WorldDays; trouble: Trouble) =
  ## Do it in both while the page of the team is open.
  let teams = days.world.current.match.teams
  let opponent = teams[days.world.current.match.findSide(arsenal).get.other].club.get
  trouble(days.world.game, opponent)
  if isAlone(): return
  let memory = days.hosted.memory
  var game = memory.readGame
  trouble(game, opponent)
  memory.writeClub(arsenal, game.clubs[arsenal])
  for id in game.clubs[arsenal].squadPlayers:
    if int(id) < game.players.len: memory.writePlayer(id, game.players[id])

proc answer(pages: Pair; control: int; where: string): int =
  ## Leave page after page in this way, up to the page of the team. Returns how many there were.
  result = 0
  while not pages.original.has(firstShirtControl):
    inc result
    let number = if pages.original.has(control): control else: doneControl
    pages.press(number, where & ", page " & $result)

proc nameBadly(days: WorldDays; pages: Pair) =
  ## Name one team after the other that has something wrong with it.
  for i, trouble in troubles:
    let where = "trouble " & $i
    days.cause(trouble)
    pages.press(doneControl, where)
    check pages.answer(noControl, where) > 0
  for title in ["No Players Selected", "Too Few Players", "Too many Ineligible Players", "Captain"]:
    check days.display.titles[title] > 0
  pages.press(doneControl, "the last time")
  pages.watchToEnd("the match")

proc nameBadly() =
  let days = newWatchedDays(mainMenu.makePath)
  let own = days.newMatchYear(differsWhenWatched = true)
  days.goTo(firstMatchDay)
  days.prepareNotes
  days.compareWalk("the matches", playMatchesAt, proc () = own.perform(matchesArePlayed),
                   proc (pages: Pair) = days.nameBadly(pages))
  days.close

proc sellHalf(memory: OriginalMemory; buyer: ClubId) =
  ## Let every other player of the teams in the first match of today belong to somebody else.
  for team in memory.readFixtures(memory.readToday.get)[0].teams:
    for i, id in memory.readClub(team).squad:
      if id.isNone or i mod 2 == 0: continue
      var player = memory.readPlayer(id.get)
      player.club = some(buyer)
      memory.writePlayer(id.get, player)

proc tellOfGuests(wantsReport: bool): tuple[questions, reports: int] =
  ## Let a person hear of their players in both teams of a match.
  const title = "Team Named"
  let days = newWatchedDays(seasonFolder / guestMonth, proc (memory: OriginalMemory) =
    memory.appoint(barcelona, 0))
  let own = days.newMatchYear(differsWhenWatched = true)
  days.goTo(guestDay)
  days.vary(proc (memory: OriginalMemory) = memory.sellHalf(barcelona))
  days.prepareNotes
  var reports = 0
  days.compareWalk("the matches", playMatchesAt, proc () = own.perform(matchesArePlayed),
                   proc (pages: Pair) =
    while pages.original.answer[].isNone:
      let isQuestion = not pages.original.has(doneControl)
      if not isQuestion and pages.original.controlNumbers.len > 1: inc reports # or it is news
      pages.press((if isQuestion: ord(wantsReport) else: doneControl), "their players"))
  result = (days.display.titles[title], reports)
  days.close

proc compareColors(computer: Computer) {.gcsafe.} =
  ## Many combinations of the clubs that have different colors, in a league and in the Champions
  ## League.
  let memory = computer.memory
  let game = memory.readGame
  var clubs: seq[ClubId]
  var known: HashSet[array[2, Colors]]
  for id, club in game.clubs:
    if not known.containsOrIncl([club.homeColors, club.awayColors]): clubs.add id
  var contest = Contest(game: game, match: memory.readMatch)
  for i in countup(0, clubs.len * clubs.len - 1, colorStep):
    contest.match.competition = some(game.famous[if i mod 3 == 0: championsLeague else: worldCup])
    contest.match.teams[homeSide].club = some(clubs[i div clubs.len])
    contest.match.teams[awaySide].club = some(clubs[i mod clubs.len])
    memory.writeMatch(contest.match)
    computer.call(chooseColorsAt, noRegisters)
    let expected = memory.readMatch
    contest.chooseColors
    for side in MatchSide:
      if contest.match.teams[side].colors != expected.teams[side].colors:
        raise newException(Mismatch, "other colors for $1".format(contest.match.teams[side]))

proc tellResults(month: string; day: int) =
  ## Play the matches of a day in a world alone, and look at the notes about them. One is watched
  ## before the others.
  let player = restoreFrom(seasonFolder / month)
  player.computer.memory.write(dayAt, uint8(day))
  let (world, watcher) = (player.computer.readWorld, newQuickWatcher())
  player.close
  let today = world.game.today.get
  world.calendar.days[today.month][today.day].fixtures[seenMatch].isToBeShown = true
  world.newMatchYear(watcher, newDoors()).perform(matchesArePlayed)
  let matches = world.calendar.fixturesOn(today)
  var expected: seq[string] = @[]
  for i, match in matches:
    let (home, away) = (match.teams[homeSide], match.teams[awaySide])
    expected.add world.game.clubs[home].shortName & " " & $match.goals[homeSide] & " " &
      world.game.clubs[away].shortName & " " & $match.goals[awaySide]
    expected.add today.shortDate & " / " & $((i + 1) * 100 div matches.len) & "%"
  check matches.len > 3
  check watcher.notes == expected

proc nameTooLate(kept: set[Bug]): QuickWatcher =
  ## Let a person name somebody who was signed too late, and hear of it. Then he may play.
  let player = restore(mainMenu)
  let (world, doors) = (player.computer.readWorld, newDoors())
  player.close
  (world.game.today, world.game.weekday) = (some(firstMatchDay), firstMatchDay.weekday)
  let house {.cursor.} = world
  var visits = 0
  doors.openSquad = proc (team: ClubId) =
    inc visits
    house.game.nameTeam(13)
    let latest = house.game.clubs[arsenal].shirts[1].wearer.get
    let league = house.game.clubs[arsenal].division.get
    house.playerAnnals[latest].eligibilities[int(league)] =
      if visits == 1: waitsForNextSeason else: isFree
  result = newQuickWatcher()
  let lines = readFile(gameFolder / commentaryFile).readComments
  let parts = world.newGameParts(result, doors, newGameStore(newFolder()), lines, kept)
  parts.perform(matchesArePlayed)
  check visits == 2

suite "a match day":
  comparedTest "tells a person what is wrong with their team":
    nameBadly()

  comparedTest "tells a person whose players another team has named":
    check tellOfGuests(wantsReport = false) == (questions: 2, reports: 0)
    check tellOfGuests(wantsReport = true) == (questions: 1, reports: 1) # they are not asked again

  test "tells each result, and how much of the day is over":
    tellResults(seasonMonth, resultDay)

  test "lets the teams wear different colors":
    let player = restore(matchDay, originalOnly)
    player.inComputer(compareColors)

  test "says who was signed too late, unless that is to stay as it was":
    let (usual, before) = (nameTooLate({}), nameTooLate({lateSigningsCupTied}))
    check usual.hasRead(" Ineligible") and not usual.hasRead(" Cup Tied")
    check before.hasRead(" Cup Tied") and not before.hasRead(" Ineligible")
