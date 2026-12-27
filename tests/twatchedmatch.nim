## A whole match that somebody watches, by the port's rules but on the original's page: the same
## page all the time, and in the end the same memory as if the original had played it.

import std/[os, unittest]
import host/[clock, computer, input, live_match]
import match_days, pairs, player, states

const
  mostSteps = 200
  speedStep = 5 ## when somebody presses the space bar, which lets the match go faster

proc goOn(pair: Pair; step: int) =
  ## Leave a page, or let the match go on.
  if pair.original.has(doneControl): pair.press(doneControl, "page " & $step)
  else:
    pair.act("step " & $step, proc (player: Player) =
      if step == speedStep: player.computer.input.pressKey(uint16(' '))
      player.wait)

proc goOn(player: Player) =
  if player.has(doneControl): player.press(doneControl) else: player.wait

proc minute(player: Player): int = player.computer.memory.readMatch.minute

suite "a match that somebody watches":
  test "goes as in the original, with a stop, a change of speed, an injury and all breaks":
    let pair = newPair(matchDay)
    pair.clearUnknowns
    pair.act("the kick-off", proc (player: Player) = player.kickOff)
    for step in 1 .. mostSteps:
      pair.goOn(step)
      if pair.original.controlNumbers == mainMenuControls: break
    check pair.original.controlNumbers == mainMenuControls
    pair.compareEverything(scratch = timesOfDay)

  test "begins again if the game was saved during it":
    let path = newFolder() / "during"
    let player = restore(matchDay)
    player.kickOff
    while player.minute < 20: player.goOn
    player.save(path)
    let other = restoreFrom(path)
    other.computer.clock.setStep(matchStep)
    other.wait
    check other.minute == 1
    for step in 1 .. mostSteps:
      other.goOn
      if other.controlNumbers == mainMenuControls: break
    check other.controlNumbers == mainMenuControls
