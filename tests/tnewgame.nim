## A new game as people begin it: from the first menu on, and into its first days.

import std/strutils
from days import clearLeftovers
import host/[computer, live_random]
import sim/random
import forgotten, known_runs, match_days, pairs, player, states, suites

const
  (newGame, firstSlot, firstTeam, yes, bestManagers) = (0, 1, 0, 1, 7)
  mostPages = 150 ## more than those days show

type Act = proc (where: string; action: proc (player: Player))

proc begin(act: Act; leagues: openArray[int]) =
  ## Create a game, from the first menu up to the first page after the choice of a team.
  proc press(number: int) =
    act("control " & $number, proc (player: Player) = player.press(number))
  proc enter(text: string) = act(text, proc (player: Player) = player.typeText(text))
  press(newGame)
  for league in leagues: press(league)
  press(doneControl)
  press(firstSlot)
  enter("!")
  press(firstTeam)
  press(yes)
  enter("Fennel")
  enter("Porter")
  press(doneControl)

proc goOn(act: Act; player: Player; days: int) =
  ## Leave each page that comes, for some days.
  var day = 0
  for page in 1 .. mostPages:
    if day == days: return
    let isInMenu = player.controlNumbers == mainMenuControls
    if isInMenu: inc day
    let next = if isInMenu: goOnControl
               elif player.has(doneControl): doneControl
               else: player.controlNumbers[0]
    let where = "page $# on day $#, $#" % [$page, $day, $player.controlNumbers]
    act(where, proc (player: Player) = player.press(next))
  raise newException(ValueError, "the days do not go by")

suite "a new game beside the original":
  comparedTest "is the same up to the first match":
    let port = newPlayer(portToCompare)
    let pair = Pair(original: if isAlone(): port else: newPlayer(originalOnly), port: port)
    pair.setForgotten
    pair.clearUnknowns
    for player in pair.players:
      player.stopTime # which every match of the original looks at
      player.computer.clearLeftovers
    for player in pair.players: player.start
    # The original draws lots for its logos, so both choose the photo behind the menu once more.
    for player in pair.players: player.computer.memory.writeRandom(Random(state: 7))
    let act: Act = proc (where: string; action: proc (player: Player)) = pair.act(where, action)
    act("the first menu again", proc (player: Player) =
      for number in [bestManagers, doneControl]: player.press(number))
    act.begin([0])
    act.goOn(pair.original, days = 6) # after that comes a team sheet
    pair.close
