## Pick a team and play a match from the kick-off to full time.

import player, states, suites

const
  lastPlayerControl = 45 ## on the page of ratings, and never there during play
  mostWaits = 2000 ## many more than half a match takes

proc finishHalf(player: Player) =
  ## Wait for the page that comes after the half. An injured player asks for a change before that.
  for _ in 1 .. mostWaits:
    if player.has(lastPlayerControl): return
    if player.has(doneControl): player.press(doneControl) else: player.wait
  fail()

suite "a match":
  test "is played to its end":
    let player = restore(inMatch)
    player.wait
    require player.has(lastPlayerControl) # where a click has stopped it
    player.press(doneControl)
    player.finishHalf
    player.press(doneControl)
    player.press(doneControl) # kick off again
    player.finishHalf
    player.press(doneControl)
    check not player.has(lastPlayerControl)
