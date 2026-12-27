## A new game as people begin it: from the first menu on, and into its first days.

import std/strutils
import player, states, suites

const
  (newGame, firstSlot, firstTeam, yes) = (0, 1, 0, 1)
  days = 4
  mostPages = 150 ## more than those days show
  leagues = [@[0, 1, 2], @[3, 4, 5], @[6, 7, 8]] ## all, three at a time

type Step = proc (where: string; action: proc (player: Player))

proc begin(step: Step; leagues: openArray[int]) =
  ## Create a game, from the first menu up to the first page after the choice of a team.
  proc press(number: int) =
    step("control " & $number, proc (player: Player) = player.press(number))
  proc enter(text: string) = step(text, proc (player: Player) = player.typeText(text))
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

proc goOn(step: Step; player: Player) =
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
    step(where, proc (player: Player) = player.press(next))
  raise newException(ValueError, "the days do not go by")

suite "a new game":
  test "begins and goes on in every country":
    for chosen in leagues:
      checkpoint("leagues " & $chosen)
      let player = newPlayer()
      player.start
      let step: Step = proc (where: string; action: proc (player: Player)) =
        checkpoint(where)
        action(player)
      step.begin(chosen)
      step.goOn(player)
      player.close
