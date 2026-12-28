## A new game as people begin it: from the first menu on, and into its first days.

import std/strutils
from days import clearLeftovers
import original_saves/live_random
import host/computer
import forgotten, match_days, pairs, player, states, suites

const
  (newGame, firstSlot, firstTeam, yes) = (0, 1, 0, 1)
  mostPages = 150 ## more than those days show
  leagues = [@[0, 1, 2], @[3, 4, 5], @[6, 7, 8]] ## all, three at a time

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

suite "the first days of a new game":
  test "begins and goes on in every country":
    for chosen in leagues:
      checkpoint("leagues " & $chosen)
      let player = newPlayer()
      player.start
      let act: Act = proc (where: string; action: proc (player: Player)) =
        checkpoint(where)
        action(player)
      act.begin(chosen)
      act.goOn(player, days = 4)
      player.close

suite "a new game beside the original":
  test "is the same up to the first match":
    let pair = Pair(original: newPlayer(originalOnly), port: newPlayer(portToCompare))
    pair.setForgotten
    pair.clearUnknowns
    for player in [pair.original, pair.port]:
      player.stopTime # which every match of the original looks at
      player.computer.clearLeftovers
    for player in [pair.original, pair.port]: player.start
    # The original draws lots for its logos.
    pair.port.computer.memory.writeRandom(pair.original.computer.memory.readRandom)
    let act: Act = proc (where: string; action: proc (player: Player)) = pair.act(where, action)
    act.begin([0])
    act.goOn(pair.original, days = 6) # after that comes a team sheet
    pair.close
