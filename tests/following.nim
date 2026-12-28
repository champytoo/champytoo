## Follow what the original draws while a player goes through its pages.

import std/[options, random, sequtils]
import host/[computer, disk, drawing, original_fonts]
import canvas, display_twins, match_days, match_offices, menu_days, pairs, player, states,
    watched_days, world_days
import mode/football_year except Player
import offices/own_year_office

type Follower* = ref object
  player*: Player
  canvas*: PlainCanvas ## a copy of all that they get to see, in the original's pixels
  commands*: seq[DrawCommand] ## since somebody last emptied it
  twin*: Twin ## of the display of a world
  days: WorldDays ## of that world
  whim: Rand ## the same in each run

const wanderSeed = 1997

proc follow*(state: State): Follower =
  ## Somebody in this state, who has not done anything yet.
  let player = restore(state)
  let follower = Follower(player: player,
                          canvas: newPlainCanvas(player.computer.disk.game.readOriginalFonts),
                          whim: initRand(wanderSeed))
  let reporter = player.computer.followDrawing(proc (command: sink DrawCommand) =
    follower.canvas.carryOut(command)
    follower.commands.add command)
  reporter.reportEverything(player.computer)
  follower

proc watch(follower: Follower): Watch =
  watchWithTwin(proc (twin: Twin) =
    follower.twin = twin
    twin.onCommand = proc (command: sink DrawCommand) =
      follower.canvas.carryOut(command)
      follower.commands.add command)

proc follow(follower: Follower; days: WorldDays) =
  follower.days = days
  follower.canvas = newPlainCanvas(days.screen.disk.game.readOriginalFonts)

proc followWorld*(state: State): Follower =
  ## The same in the main menu of a world in this state, whose pages the port's own display draws.
  ## It begins with the next page.
  result = Follower(whim: initRand(wanderSeed))
  let menus = newMenuDays(state.makePath, watch = result.watch)
  result.follow(menus.days)
  result.player = menus.openMainMenu

proc followMatchDay*(): Follower =
  ## The same on the day of a person's first match. The page of their team is open.
  result = Follower(whim: initRand(wanderSeed))
  let days = newWatchedDays(mainMenu.makePath, watch = result.watch)
  result.follow(days)
  days.goTo(firstMatchDay)
  days.vary(healArsenal)
  let own = days.newMatchOffice
  let port = new Option[Player]
  days.walkStep("the matches", proc () = discard days.hosted.call(playMatchesAt, []),
                proc () = own.perform(matchesArePlayed),
                proc (pages: Pair) = port[] = some(pages.port))
  result.player = port[].get

proc close*(follower: Follower) =
  if follower.twin == nil: follower.player.close else: follower.days.close

func safeControls(player: Player): seq[int] =
  ## The controls that do not let days go by.
  let numbers = player.controlNumbers
  let slow = if numbers == mainMenuControls: goOnControl
             elif firstShirtControl in numbers: doneControl
             else: -1
  numbers.filterIt(it != slow)

proc wander*(follower: Follower): int {.discardable.} =
  ## Press one of the controls, and return which.
  result = follower.whim.sample(follower.player.safeControls)
  follower.player.press(result)
