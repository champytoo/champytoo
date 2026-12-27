## Snapshots that tests start from, made when they are first needed. They hold the original's memory
## and stay in work/.

import std/[os, times]
import host/[clock, original, snapshot]
import player

type State* = enum
  created = "created" ## at the choice of a club in a new English game
  mainMenu = "main-menu" ## in the main menu on the first day, as the manager of Arsenal
  matchDay = "match-day" ## at the choice of a team for Arsenal's first match
  inMatch = "in-match" ## in that match, which a click has stopped after the kick-off
  unattended = "unattended" ## on the first day of an English game without a human manager

const
  stateFolder* = currentSourcePath.parentDir.parentDir / "work" / "states" / "nim"
  mainMenuControls* = [0, 1, 2, 3, 4, 5, 6]
  goOnControl* = 0
  firstShirtControl* = 64 ## a shirt number, only there when a team has to be picked
  leaguesControls = [0, 0, doneControl, 1]
  seasonFolder* = stateFolder / "season" ## with a snapshot of each month, if it was recorded
  boxes = [0, 3, 5, 14, 7, 12, 15, 22, 30, 29, 26, 19, 2, 28, 21, 13] ## of the players to pick
  yesControl = 1
  matchStep = initDuration(milliseconds = 50) ## the match waits by the clock, so let it run

proc restore*(state: State; options = OriginalOptions()): Player

proc playMatch(player: Player) =
  ## Pick the team by dragging each number to the box of a player, and kick off.
  for i, box in boxes: player.drag(firstShirtControl + i, box)
  for number in [doneControl, doneControl, yesControl]: # past the captain's page
    player.press(number)
  player.computer.clock.setStep(matchStep)
  player.press(doneControl)
  player.click(320, 240)

proc make(state: State): Player =
  case state
  of created:
    result = newPlayer()
    result.start
    for number in leaguesControls: result.press(number)
    result.typeText("Fennel")
  of mainMenu:
    result = restore(created)
    for number in [0, 1]: result.press(number)
    result.typeText("Fennel")
    result.typeText("Porter")
    result.press(doneControl)
    while result.controlNumbers == [doneControl]: # pages of news
      result.press(doneControl)
  of matchDay:
    result = restore(mainMenu)
    while not result.has(firstShirtControl):
      let isInMenu = result.controlNumbers == mainMenuControls
      result.press(if isInMenu: goOnControl else: doneControl)
  of inMatch:
    result = restore(matchDay)
    result.playMatch
  of unattended:
    result = newPlayer(OriginalOptions(arguments: "eng", takesShortcuts: true))
    result.start
    for number in [0, 0, doneControl]: result.press(number)

proc save*(player: Player; path: string) =
  ## Save where a player is, for `restoreFrom`.
  createDir(path.parentDir)
  let unfinished = path & "." & $getCurrentProcessId() # another test may make the same one
  player.computer.saveSnapshot(player.original.program, unfinished)
  moveFile(unfinished, path)

proc restoreFrom*(path: string; options = OriginalOptions()): Player =
  result = newPlayer(options)
  result.computer.restoreSnapshot(path)

proc makePath*(state: State): string =
  ## Where the snapshot of a state is, which is made if it is missing.
  result = stateFolder / $state & "-" & $snapshotVersion
  if not fileExists(result):
    let player = state.make
    player.save(result)
    player.original.close

proc restore*(state: State; options = OriginalOptions()): Player =
  ## Somebody whose game is in that state.
  restoreFrom(state.makePath, options)
