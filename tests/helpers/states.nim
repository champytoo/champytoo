## Snapshots that tests start from, made when they are first needed.

import std/[options, os, strutils, times]
import player
import ../host/[addresses, devices, live_competitions, original, slots, snapshot]
import original_saves/[game_reader, original_memory]
import sim/calendar
import sim/games except Player
from ../invented/invented_game import isInvented
from ui/notices import gameName
from world/worlds import World
from io/bytes import firstYear

export calendar, firstYear

# --- States ---
# Snapshots that tests start from, made when they are first needed. They hold the original's memory
# and stay in work/.

type State* = enum
  starting = "starting" ## in the first menu, before there is any game
  created = "created" ## at the choice of a club in a new English game
  mainMenu = "main-menu" ## in the main menu on the first day, as the manager of Arsenal
  matchDay = "match-day" ## at the choice of a team for Arsenal's first match
  inMatch = "in-match" ## in that match, which a click has stopped after the kick-off
  unattended = "unattended" ## on the first day of an English game without a human manager
  severalManagers = "several-managers" ## in the main menu, with two people more

const
  originalPages = OriginalOptions(showsOwnPages: false)
    ## ChampyToo has nothing to go on from in the middle of its own pages.
  stateFolder* = currentSourcePath.parentDir.parentDir.parentDir / "work" / "states" / "nim"
  mainMenuControls* = [0, 1, 2, 3, 4, 5, 6]
  goOnControl* = 0
  firstShirtControl* = 64 ## a shirt number, only there when a team has to be picked
  leaguesControls = [0, 0, doneControl, 1]
  seasonFolder* = stateFolder / "season" ## with a snapshot of each month, if it was recorded
  seasonState* = seasonFolder / "1998-02" ## in the middle of the season, when contracts soon end
  firstDay* = "1997-07" ## of a season
  seasonOptions* = OriginalOptions(takesShortcuts: true, showsOwnPages: false)
  boxes = [0, 3, 5, 14, 7, 12, 15, 22, 30, 29, 26, 19, 2, 28, 21, 13] ## of the players to pick
  yesControl* = 1
  (managersControl, addControl) = (3, 3)
  matchStep* = initDuration(milliseconds = 50) ## the match waits by the clock, so let it run

let keptFolder* = if gameFolder.isInvented: newFolder() else: stateFolder
  ## Those of an invented game are not kept, as nobody would notice that it became another.

func seasonsFolder*(leagues: set[Country]): string =
  ## Where the days of a season with these leagues are, if `league_seasons` recorded it.
  var names: seq[string]
  for country in leagues: names.add $country
  stateFolder / "seasons" / names.join("-")

proc restore*(state: State; options = OriginalOptions()): Player

proc goToTeam*(player: Player) =
  ## Let the days pass until a team has to be picked.
  while not player.has(firstShirtControl):
    let isInMenu = player.controlNumbers == mainMenuControls
    player.press(if isInMenu: goOnControl else: doneControl)

proc kickOff*(player: Player) =
  ## Pick the team by dragging each number to the box of a player, let the match begin, and stop it.
  for i, box in boxes: player.drag(firstShirtControl + i, box)
  for number in [doneControl, doneControl, yesControl]: # past the captain's page
    player.press(number)
  player.computer.clock.setStep(matchStep)
  player.press(doneControl)
  player.click(320, 240)

proc addManagers(player: Player) =
  ## Let two more people play.
  for number in [managersControl, addControl]: player.press(number)
  for (team, name) in [(3, "Second"), (8, "Third")]:
    for number in [team, yesControl]: player.press(number)
    player.typeText(name)
    player.typeText("Person")
  for number in [doneControl, doneControl]: player.press(number)

proc make(state: State): Player =
  case state
  of starting:
    result = newPlayer(originalPages)
    result.start
  of created:
    result = restore(starting, originalPages)
    for number in leaguesControls: result.press(number)
    result.typeText("Fennel")
  of mainMenu:
    result = restore(created, originalPages)
    for number in [0, 1]: result.press(number)
    result.typeText("Fennel")
    result.typeText("Porter")
    result.press(doneControl)
    while result.controlNumbers == [doneControl]: # pages of news
      result.press(doneControl)
  of matchDay:
    result = restore(mainMenu, originalPages)
    result.goToTeam
  of inMatch:
    # By the original's own rules: with ChampyToo's a saved match begins again.
    result = restore(matchDay, originalPages)
    result.kickOff
  of unattended:
    result = newPlayer(OriginalOptions(arguments: "eng", showsOwnPages: false))
    result.start
    for number in [0, 0, doneControl]: result.press(number)
  of severalManagers:
    result = restore(mainMenu, originalPages)
    result.addManagers

proc save*(player: Player; path: string) =
  ## Save where a player is, for `restoreFrom`.
  createDir(path.parentDir)
  let unfinished = path & "." & $getCurrentProcessId() # another test may make the same one
  player.computer.saveSnapshot(player.original.program, unfinished)
  moveFile(unfinished, path)

proc restoreFrom*(path: string; options = OriginalOptions()): Player =
  result = newPlayer(options)
  result.computer.restoreSnapshot(path)
  result.computer.memory.writeBytes(programTitleAt, gameName & "\0")

proc makePath*(state: State): string =
  ## Where the snapshot of a state is, which is made if it is missing.
  result = keptFolder / $state & "-" & $snapshotVersion
  if not fileExists(result):
    let player = state.make
    player.save(result)
    player.close

proc findDay(name, month: string; day: int): Option[string] =
  ## Where the snapshot of a day is, if its month was recorded. It is made if it is missing, which
  ## takes a while.
  let path = stateFolder / name & "-" & $snapshotVersion
  if fileExists(path): return some(path)
  if not fileExists(seasonFolder / month): return
  let player = restoreFrom(seasonFolder / month, seasonOptions)
  player.playDays(day - 1)
  player.save(path)
  player.close
  some(path)

proc findSeasonEnd*(): Option[string] = findDay("season-end", "1998-07", 15)
  ## The day before that. The season ends then, as a world championship comes first.

proc restore*(state: State; options = OriginalOptions()): Player =
  ## Somebody whose game is in that state.
  restoreFrom(state.makePath, options)

proc readWorld*(player: player.Player): World =
  ## The world of the original, which is not needed any more.
  result = player.computer.readWorld
  player.close

# --- Other seasons ---
# Other days and seasons than those of the snapshots.

proc setToday*(memory: OriginalMemory; date: Date) =
  for i, part in [date.day, date.month, date.year - firstYear]:
    memory.write(todayAt[i], uint8(part))
  memory.write(weekdayAt, uint8(ord(date.weekday) + 1))

proc hearNews*(memory: OriginalMemory) = memory.write(isSilentAt, 0'u8)
  ## Let people be told of what happens.

proc beginSeason*(memory: OriginalMemory; season: int) =
  ## Let it be the first day of a season that begins in this year, before any match is arranged.
  memory.setToday(seasonStart.dateIn(season))
  memory.clearCalendar
  memory.write(seasonAt, uint8(season - firstYear))
  memory.hearNews

proc setLastFinal*(memory: OriginalMemory; cup: CompetitionId; winner = none(ClubId);
                   second = none(ClubId)) =
  ## Change who won a competition the last time, or who was second.
  const (winnerAt, secondAt) = (0x5D7'u32, 0x5D9'u32)
  if winner.isSome: memory.write(cup.placeOf.address + winnerAt, int16(winner.get))
  if second.isSome: memory.write(cup.placeOf.address + secondAt, int16(second.get))
