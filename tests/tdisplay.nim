## The port's own display against the original's screen: the same pages have to have the same
## pixels, and the same clicks the same answers. `display_twins.nim` compares them whenever
## something happens.
##
## With COMPARE_DISPLAYS set, `player.nim` does that in all other tests too.

import std/options
import app/player_input
import host/[computer, input, original, page_display]
import play/menus/menus
import ui/[display, match_report, tactics]
import display_twins, following, player, states, suites

const
  wanderSteps = 30
  waits = 60 ## for the player during a match
  mostSteps = 1000 ## up to the end of a day
  lastPlayer = 45 ## on the page of ratings
  (somebody, somewhere) = (playerTarget + 2, placeTarget + 13)
  fastKey = uint16(' ')
  request = TextRequest(title: "A Title", prompt: "Please enter something", mostLetters: 8)

proc restoreTwin(state: State): (Player, Twin) =
  ## Somebody whose pages are compared, and what compares them.
  var twin: Twin
  let watch = watchWithTwin(proc (made: Twin) = twin = made)
  let player = restore(state, OriginalOptions(watch: watch))
  (player, twin)

proc openTactics(player: Player) =
  ## Open the page of tactics of the own team during a match.
  while not player.has(lastPlayer): player.wait
  for target in tacticsTargets:
    player.press(target)
    if player.isDraggable(somebody): return
    player.press(doneControl)

proc watchMatch(player: Player) =
  ## Look at everything about a match that was stopped, and let it go on.
  while not player.has(lastPlayer): player.wait
  for view in [homePlayersView, incidentsView, statisticsView, awayPlayersView]:
    player.press(ord(view))
  for target in tacticsTargets:
    player.press(target)
    if player.isDraggable(somebody): player.drag(somebody, somewhere)
    player.press(doneControl)
  let control = countTargets.a
  for number in [control, control + 1]:
    if player.has(number): player.press(number)
  player.press(doneControl)
  player.computer.input.pressKey(fastKey)
  for _ in 1 .. waits:
    if player.has(doneControl): player.press(doneControl) else: player.wait

proc finishMatches(player: Player) =
  ## Leave every page until all matches of the day are over.
  for _ in 1 .. mostSteps:
    if player.answer[].isSome: return
    if player.has(doneControl): player.press(doneControl) else: player.wait
  raise newException(CatchableError, "the matches do not end")

proc typeSomething(player: Player) =
  player.perform(proc () = discard player.computer.newHostDisplay.letType(request))
  for letter in "Goal": player.computer.input.pressKey(uint16(letter))
  player.computer.input.pressKey(backspaceKey.toBios)
  player.typeText("x")

suite "both displays":
  test "show the same pages and give the same answers":
    for state in [mainMenu, severalManagers]:
      let follower = followWorld(state)
      for _ in 1 .. wanderSteps: follower.wander
      check follower.twin.pageCount >= wanderSteps
      follower.close

  test "drag the same players and show the same match":
    let follower = followMatchDay()
    follower.player.kickOff
    follower.player.watchMatch
    follower.player.finishMatches
    check follower.twin.pageCount > 20
    check follower.twin.changeCount > 100
    check follower.twin.noteCount > 0
    follower.close

  test "let a button look the same while it is held":
    for (menu, number) in [(1, 0), (2, doneControl), (3, 0)]:
      let follower = followWorld(mainMenu)
      follower.player.press(menu)
      follower.player.holdAt(number)
      follower.twin.compareHeld
      follower.close

  test "show the same outline of what is dragged":
    for place in [(635, 475), (2, 3)]:
      let follower = followMatchDay()
      follower.player.kickOff
      follower.player.openTactics
      follower.player.holdAt(somebody, (400, 300), place)
      follower.twin.compareDragged
      follower.close

  test "take the same text":
    let (player, twin) = restoreTwin(mainMenu)
    player.typeSomething
    check twin.changeCount == 6
    player.close
