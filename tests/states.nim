## Snapshots that tests start from, made when they are first needed. They hold the original's memory
## and stay in work/.

import std/os
import host/[original, snapshot]
import player

type State* = enum
  created = "created" ## at the choice of a club in a new English game
  mainMenu = "main-menu" ## in the main menu on the first day, as the manager of Arsenal
  matchDay = "match-day" ## at the choice of a team for Arsenal's first match

const
  folder = currentSourcePath.parentDir.parentDir / "work" / "states" / "nim"
  mainMenuControls* = [0, 1, 2, 3, 4, 5, 6]
  goOnControl* = 0
  firstShirtControl* = 64 ## a shirt number, only there when a team has to be picked
  leaguesControls = [0, 0, doneControl, 1]

proc restore*(state: State; options = OriginalOptions()): Player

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

proc restore*(state: State; options = OriginalOptions()): Player =
  ## Somebody whose game is in that state.
  let path = folder / $state
  if not fileExists(path):
    createDir(folder)
    let player = state.make
    let unfinished = path & "." & $getCurrentProcessId() # another test may make the same one
    player.computer.saveSnapshot(player.original.program, unfinished)
    moveFile(unfinished, path)
    player.original.close
  result = newPlayer(options)
  result.computer.restoreSnapshot(path)
