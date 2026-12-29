## Looking at the pages of teams and players, and at all that they lead to.

import std/options
import differences, known_runs, match_days, pairs, player, states, watched_days, world_days
import ../host/[addresses, computer, devices, live_competitions, live_game, player_bridges,
                processor, slots]
import original_saves/original_memory
import play/[doors, whole_game]
import play/teams/[opened_pages, team_pages]
import sim/[bugs, lists]
import sim/matches/matches
import ui/page_parts
import world/[game_store, guests]
import world/worlds except Player
from walks import arsenal

# --- Open pages ---
# The pages of teams and people that names on the pages of a world lead to.

const (managerPages, playerPages, clubPages) = (1, 2, 3) ## in the original's counts of open pages

proc whileOpen(screen: Computer; kind: int; showPage: proc () {.gcsafe.}) =
  ## Count a page of this kind until it is left: from the second on no names lead to another one.
  proc count(change: int) =
    var counts = screen.memory.readPageCounts
    counts[kind] = uint8(int(counts[kind]) + change)
    screen.memory.writePageCounts(counts)
  count(1)
  showPage()
  count(-1)

proc openPages*(days: WorldDays; doors: Doors; teamPages: TeamPages) =
  ## Let the names on the world's pages lead to its own pages.
  let doors {.cursor.} = doors
  let teamPages {.cursor.} = teamPages
  let screen {.cursor.} = days.screen
  doors.openSquad = proc (team: ClubId) =
    screen.whileOpen(clubPages, proc () = teamPages.showTeam(team))
  doors.openPlayer = proc (player: PlayerId) =
    screen.whileOpen(playerPages, proc () = teamPages.showPlayer(player))
  doors.openManager = proc (manager: ManagerId) =
    screen.whileOpen(managerPages, proc () = teamPages.showManager(manager))
  doors.openReport = proc (report: MatchReport) = teamPages.showReport(report)
  days.openBy(doors)

# --- Visits ---
# Looking at the pages of teams and players, and at all that they lead to: at those of a world and
# at the original's.

type TeamVisit* = object
  days*: WorldDays
  parts*: GameParts
  hasMatch: bool

const
  forLooks = 0 ## a team is filled up to be looked at, not for a match
  mostSteps = 30

proc newTeamVisit*(path: string; prepare: proc (memory: OriginalMemory) = nil): TeamVisit =
  let days = newWorldDays(path, proc (memory: OriginalMemory) =
    memory.write(settingUpAt, 1'u8)
    memory.lengthenDash
    if prepare != nil: prepare(memory))
  if not isAlone(): days.hosted.mendSlips
  let parts = days.world.newGameParts(days.display, days.newPhotoDoors, newGameStore(newFolder()),
                                      lines = @[], kept = pageBugs)
  parts.teamPages.ignoresShirtClicks = true
  days.openPages(parts.doors, parts.teamPages)
  days.display.game = parts.shownWorld
  TeamVisit(days: days, parts: parts)

template world*(visit: TeamVisit): World = visit.days.world

template game*(visit: TeamVisit): untyped = visit.days.world.game

proc close*(visit: TeamVisit) = visit.days.close

proc openSquad*(visit: TeamVisit; team: ClubId; where: string; walk: proc (pages: Pair)) =
  let (days, doors) = (visit.days, visit.parts.doors)
  days.walkStep(where, proc () = discard days.hosted.call(showSquadAt, {eax: int(team)}),
                proc () = doors.openSquad(team), walk)

proc openPlayer*(visit: TeamVisit; id: PlayerId; where: string; walk: proc (pages: Pair)) =
  let (days, doors) = (visit.days, visit.parts.doors)
  days.walkStep(where, proc () = discard days.hosted.call(showPlayerAt, {eax: int(id)}),
                proc () = doors.openPlayer(id), walk)

proc fillUp*(visit: TeamVisit; team: ClubId) =
  ## Let players be made up for a team that has too few.
  let days = visit.days
  days.doStep("filling " & $team,
              proc () = discard days.hosted.call(fillUpAt, {eax: int(team), edx: forLooks}),
              proc () = days.world.fillUpTeam(team))

proc change*(visit: TeamVisit; team: ClubId; change: proc (club: var Club)) =
  ## Change a team in both games.
  change(visit.game.clubs[team])
  if isAlone(): return
  let memory = visit.days.hosted.memory
  var club = memory.readClub(team)
  change(club)
  memory.writeClub(team, club)

proc goBackTo*(pages: Pair; where: string; isBack: proc (): bool) =
  ## Leave all pages that something has led to, by whatever button is the last one there.
  for step in 1 .. mostSteps:
    if isBack(): return
    let back = if pages.original.has(doneTarget): doneTarget
               else: pages.original.controlNumbers[^1]
    pages.press(back, where & ", back by " & $back)
  raise newException(Mismatch, where & ": there is no way back")

proc addDeeds(memory: OriginalMemory) =
  ## Let some players of Arsenal have been shown cards, scored, or be hurt, and one be the best.
  var match = memory.readMatch
  match.bestShirt = 8
  match.bestTeam = some(arsenal)
  template appearances: untyped = match.teams[match.findSide(arsenal).get].appearances
  for (number, status, minuteOff, yellowCards, redCard) in [
      (1, AppearanceStatus.playing, 0, 0, 0), (2, sentOff, 17, 1, 1), (5, injured, 21, 0, 0),
      (8, AppearanceStatus.playing, 0, 1, 0), (9, sentOff, 25, 2, 1),
      (10, AppearanceStatus.playing, 0, 1, 0)]:
    appearances[number].status = status
    appearances[number].minuteOff = minuteOff
    appearances[number].yellowCards = yellowCards
    appearances[number].redCard = redCard
    appearances[number].rating = number mod 10
    appearances[number].goals = number mod 3
  memory.writeMatch(match)

proc newTeamVisit*(state: State; prepare: proc (memory: OriginalMemory) = nil): TeamVisit =
  ## In a state that may be right before a match, or in the middle of one.
  result = newTeamVisit(state.makePath, proc (memory: OriginalMemory) =
    if state == inMatch: memory.addDeeds
    if prepare != nil: prepare(memory))
  result.hasMatch = state in {matchDay, inMatch}
  if not result.hasMatch: return
  result.world.current = result.days.screen.readCurrentMatch
  # Whatever is looked at until the end of a match has the same photo, see `playOnPhoto`.
  result.parts.doors.showPhoto = proc (files: seq[string]) = discard

proc compareGames*(visit: TeamVisit; where: string) =
  ## Also the match that is played, but not the names in it, which are only noted with the ratings.
  if not visit.hasMatch:
    visit.days.compareWorlds(where)
    return
  let world = visit.world
  let current = world.current
  world.current = CurrentMatch()
  visit.days.compareWorlds(where)
  world.current = current
  note($current.match)
  if isAlone(): return
  let difference = findDifference(visit.days.hosted.readCurrentMatch.match, current.match)
  if difference != "": raise newException(Mismatch, where & ", the match" & difference)
