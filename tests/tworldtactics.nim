## The pages of tactics of a world against the original's, before a match and during it.

import std/[options, os]
import known_runs, pairs, player, states, suites, visits, walks, world_days
import host/[computer, input, processor]
import mode/tactics as tacticsPage
import sim/[clubs, formations, lists, matches]
import ui/tactics
from sim/lineups import takeFormation

const
  showTacticsAt = 0x6CBDC'u32
  firstTeam = 5 ## those before are no real teams
  teamStep = 97
  noControl = 0
  yesControl = 1
  freeShirt = 15 ## that nobody wears
  seasonState = seasonFolder / "1998-02"

  # What to drag where, and with which button.
  places = [(2, 20, leftButton), (0, 13, leftButton), (3, 30, leftButton), (9, 0, leftButton),
            (4, 18, rightButton), (5, 7, rightButton), (6, 0, rightButton), (7, 28, leftButton),
            (8, 8, leftButton), (10, 9, leftButton), (1, 21, rightButton), (1, 26, leftButton),
            (1, 1, leftButton), (3, 21, rightButton)]
  placesInMatch = [(2, 13, leftButton), (6, 30, rightButton)]
  exchanges = [(1, 2), (12, 13), (3, 12), (13, 4), (5, doneControl), (3, 14), (15, 6), (14, 7)]
  exchangesOfKeepers = [(12, 0), (3, 11)] ## so that somebody else gets his place

  captains = dutyTargets[captaincy]
  penaltyTakers = dutyTargets[penalties]
  cornerTakers = dutyTargets[corners]
  freeKickTakers = dutyTargets[freeKicks]
  marks = [(captains, captains + 4), (captains + 4, nameTarget + 6),
           (captains + 6, nameTarget + 13), (captains + 6, doneControl),
           (penaltyTakers + 8, penaltyTakers + 1), (penaltyTakers + 1, nameTarget + 2),
           (cornerTakers + 10, nameTarget + 8), (cornerTakers + 8, cornerTakers + 9),
           (freeKickTakers + 7, nameTarget + 10)]
  shootoutMarks = [(penaltyTakers + 8, penaltyTakers + 2), (penaltyTakers + 2, nameTarget + 9),
                   (penaltyTakers + 3, penaltyTakers + 10)]

proc dress(club: var Club) =
  ## Give the first players of the squad the shirts, but one to nobody, and name the captain.
  for number, shirt in club.shirts.mpairs:
    shirt.wearer = if number == freeShirt: none(PlayerId) else: club.squad[number - 1]
  club.captain = 1
  club.isCaptainChosen = false

proc open(visit: TeamVisit; request: TacticsRequest; where: string; walk: proc (pages: Pair)) =
  let (days, backstage) = (visit.days, visit.offices.backstage)
  days.walkStep(where, proc () =
    discard days.hosted.call(showTacticsAt, {eax: int(request.team), edx: ord(request.side),
                                             ebx: ord(request.isShootout)}),
    proc () = days.display.showTactics(backstage, request), walk)

proc pressButtons(pages: Pair; where: string) =
  ## Every formation and style, there and back.
  for (target, count) in [(formationTarget, allFormations.len), (styleTarget, styles.len)]:
    let (number, button) = (target, where & ", button " & $target)
    for i in 0 .. count: pages.press(number, button & ", " & $i)
    for i in 0 .. count:
      pages.act(button & " back, " & $i, proc (player: Player) = player.pressLeftHalf(number))

proc drag(pages: Pair; number, target: int; where: string; button = leftButton) =
  ## Drag a control onto another, and leave the message that this may lead to.
  let place = where & ", from " & $number & " to " & $target
  pages.act(place, proc (player: Player) = player.drag(number, target, button))
  if not pages.original.has(formationTarget): pages.press(doneControl, place & ", message")

proc dragAll(pages: Pair; list: openArray[(int, int)]; where: string) =
  for (number, target) in list: pages.drag(number, target, where)

proc movePlayers(pages: Pair; list: openArray[(int, int, MouseButton)]; where: string) =
  for (player, place, button) in list:
    pages.drag(playerTarget + player, placeTarget + place, where, button)

proc usePage(state: State) =
  ## Everything on the page before a match.
  let (visit, where) = (newTeamVisit(state), $state)
  visit.change(arsenal, dress)
  visit.open(TacticsRequest(team: arsenal), where, proc (pages: Pair) =
    pages.dragAll(marks, where)
    pages.movePlayers(places, where)
    pages.drag(playerTarget + 2, doneControl, where)
    for number in [undoTarget, rulesTarget, doneControl, nameTarget, doneControl]:
      pages.press(number, where & ", button " & $number)
    pages.pressButtons(where)
    pages.drag(marks[0][0], marks[0][1], where)
    pages.press(doneControl, where & ", done"))
  visit.compareGames(where)
  visit.close

proc nameTakers() =
  ## Before a shootout five players are named.
  let visit = newTeamVisit(matchDay)
  visit.change(arsenal, dress)
  visit.open(TacticsRequest(team: arsenal, isShootout: true), "a shootout", proc (pages: Pair) =
    pages.dragAll(shootoutMarks, "a shootout")
    pages.press(doneControl, "a shootout, done"))
  visit.compareGames("a shootout")
  visit.close

proc changeTeam(pages: Pair; where: string; answer: int) =
  ## Bring players on, and answer the question at the end.
  pages.dragAll(exchanges, where)
  for number in [formationTarget, undoTarget]: pages.press(number, where & ", button " & $number)
  pages.dragAll(exchangesOfKeepers, where)
  pages.press(formationTarget, where & ", another formation")
  pages.movePlayers(placesInMatch, where)
  pages.press(doneControl, where & ", done")
  pages.press(answer, where & ", answer")

proc playOn(answer: int) =
  ## Change a team during a match, on its page alone.
  let visit = newTeamVisit(inMatch)
  template match: untyped = visit.days.world.current.match
  let (ours, theirs) = (match.findSide(arsenal).get, match.findSide(arsenal).get.other)
  visit.open(TacticsRequest(team: match.teams[theirs].club.get, side: theirs), "the opponent",
             proc (pages: Pair) = pages.press(doneControl, "the opponent, done"))
  visit.open(TacticsRequest(team: arsenal, side: ours), "in a match",
             proc (pages: Pair) = pages.changeTeam("in a match", answer))
  visit.compareGames("in a match")
  visit.close

proc loseSomebody() =
  ## Without No. 8 a team that attacks in 5-3-2 stands like one that does not. The page still knows
  ## which it was if he goes while it is open, as he does when he is lent from his own page.
  const (attacking, tellsApart) = (14, 8)
  let visit = newTeamVisit(mainMenu)
  visit.change(arsenal, proc (club: var Club) =
    club.dress
    club.takeFormation(attacking))
  visit.open(TacticsRequest(team: arsenal), "a gap", proc (pages: Pair) =
    pages.press(nameTarget, "a gap, the page of a player")
    visit.change(arsenal, proc (club: var Club) = club.shirts[tellsApart].wearer = none(PlayerId))
    pages.press(doneControl, "a gap, back")
    pages.press(doneControl, "a gap, done"))
  visit.compareGames("a gap")
  visit.close

proc glanceAtTeams(path: string) =
  ## Every so many teams from everywhere: some with shirts, some of these with made-up players.
  let visit = newTeamVisit(path)
  for number in countup(firstTeam, visit.game.clubs.len - 1, teamStep):
    let (team, where) = (ClubId(number), "team " & $number)
    if number mod 3 == 0: visit.fillUp(team)
    if number mod 2 == 0: visit.change(team, dress)
    visit.open(TacticsRequest(team: team), where,
               proc (pages: Pair) = pages.press(doneControl, where & ", done"))
  visit.compareGames("the teams")
  visit.close

suite "the page of tactics in a world":
  for state in [mainMenu, matchDay]:
    comparedTest "is the original's before a match, " & $state:
      usePage(state)

  comparedTest "keeps the formation when a player goes meanwhile":
    loseSomebody()

  comparedTest "is the original's before a shootout":
    nameTakers()

  for answer in [noControl, yesControl]:
    comparedTest "is the original's during a match, " & $answer:
      playOn(answer)

  comparedTest "is the original's for teams from everywhere":
    glanceAtTeams(mainMenu.makePath)

  comparedTest "is the original's in the middle of a season":
    if fileExists(seasonState): glanceAtTeams(seasonState) else: skip()
