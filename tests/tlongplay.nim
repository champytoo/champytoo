## Somebody plays for hours: the game must not break, nor take more and more memory.

import host/computer
import pairs, player, states, suites

const
  waitForClick = 0x13CE0'u32
  smallRoutine = 0x34AA4'u32
  manyCalls = 3_500_000 ## Unicorn's own memory for code would be full after three million
  squadControl = 2 ## of the main menu
  viewControl = 1 ## of the page of a team
  visits = 6
  mostGrowth = 30_000_000 ## bytes, while each visit once took nineteen million

proc callOften(player: Player; seen: ref int) =
  ## Call one of the original's routines very often within the next step of a page.
  player.computer.onReaching(waitForClick, proc (computer: Computer) =
    inc seen[]
    if seen[] == 1:
      for _ in 1 .. manyCalls: computer.call(smallRoutine, noRegisters))

proc countSteps(callsSomething: bool): int =
  ## How often a page looks for a click, by what is done on each such occasion.
  let player = restore(mainMenu, originalOnly)
  let steps = new int
  player.computer.onReaching(waitForClick, proc (computer: Computer) =
    inc steps[]
    if callsSomething: computer.call(smallRoutine, noRegisters))
  player.press(squadControl)
  player.close
  steps[]

proc measureMemory(player: Player; used: ref int) =
  ## Note how much memory the port uses on the original's thread, whenever it waits for the player.
  let act = player.computer.onRequest
  player.computer.onRequest = proc (computer: Computer) =
    used[] = getOccupiedMem()
    act(computer)

suite "a long game":
  test "goes on after millions of calls from one part of it to the other":
    let player = restore(mainMenu, originalOnly)
    let seen = new int
    player.callOften(seen)
    player.press(squadControl)
    let numbers = player.controlNumbers
    check numbers != mainMenuControls
    player.press(doneControl)
    check player.controlNumbers == mainMenuControls
    check seen[] > 1
    player.close

  test "does a step once, whether it calls something or not":
    check countSteps(callsSomething = true) == countSteps(callsSomething = false)

  test "takes no more memory for pages that were left":
    let player = restore(mainMenu)
    let used = new int
    player.measureMemory(used)
    var before: int
    for visit in 1 .. 2 * visits:
      if visit == visits: before = used[]
      player.press(squadControl)
      player.press(viewControl)
      while player.controlNumbers != mainMenuControls: player.press(doneControl)
    check before > 0
    check used[] - before < mostGrowth
    player.close
