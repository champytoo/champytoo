## How a player finds a saved game of the original, and how it goes on in ChampyToo.

import std/[deques, options, os, sequtils, strutils, times]
import helpers/[creations, other_programs, own_games, states, suites, world_days]
import host/[addresses, computer, devices, live_game, original, original_year, page_display,
             processor, slots]
import io/game_files
import original_saves/[original_folder, original_memory, stored_games, world_reader]
import play/everybody
import play/days/football_year
import play/matches/match_host
import play/teams/team_pages
import sim/random
import ui/[competition_menus, list_pages, menus, messages, page_parts]
import world/game_store
import world/worlds except Player
import sim/matches/contests except Place
from helpers/folders import homeVariable
from helpers/player import close, computer, gameFolder, newFolder

# --- Finding a game ---
# The pages on which the player finds a game of the original and keeps it.

const
  small = SaveFormat(program: eightMegabytes, version: version293)
  oldSmall = SaveFormat(program: eightMegabytes, version: version281)
  begin = startTargets[importItem]
  no = 0
  firstRow = firstPickTarget
  chosenSlot = 3
  inOlderGame = "What is missing was made up"

template whileAtHome(home: string; action: untyped): untyped =
  ## Do something while the player's own folder, where the search begins, is this one.
  let before = getEnv(homeVariable)
  putEnv(homeVariable, home)
  try: action
  finally: putEnv(homeVariable, before)

proc play(own, home: string; words: openArray[string]; clicks: varargs[int]): Played =
  whileAtHome(home): own.playUntilClosed(newAutosave(own / "autosave"), words, clicks)

func says(played: Played; text: string): bool =
  ## Did a page say this? The words of a letter are drawn one by one.
  for texts in played.clicker.texts:
    if text in texts.deduplicate(isSorted = true).join(" "): return true
  false

proc fill(folder: string; count: int) =
  ## Make so many folders in one, and one that is hidden.
  for number in 1 .. count: createDir(folder / "Folder " & align($number, 2, '0'))
  createDir(folder / ".hidden")

proc copyGame(folder: string): string =
  result = newFolder()
  for file in walkFiles(folder / "*"): copyFile(file, result / file.extractFilename)

proc playWithout(folder: string): Played =
  ## Choose a game that is taken away while the page with it is shown.
  proc prepare(clicker: Clicker; world: World) =
    clicker.numbers = [begin].toDeque
    clicker.decide = proc (clicker: Clicker) =
      removeDir(folder)
      clicker.decide = nil
      clicker.leaves = true
      clicker.numbers = [chosenSlot, doneTarget].toDeque
      clicker.click(firstRow)
  whileAtHome(folder): newFolder().playWith(newAutosave(""), Random(state: 1), prepare)

func dayOf(world: World): Option[Date] = world.game.today

suite "the import of a game":
  let folder = saveGame(small)
  let date = listOriginalGames(folder)[0].date

  test "leads from the first menu to the game":
    let own = newFolder()
    let played = own.play(folder, [], begin, firstRow, chosenSlot,
                          ord(squadsItem))
    check not played.says(inOlderGame)
    check date.isSome and newGameStore(own).restore(chosenSlot).dayOf == date
    check played.world.dayOf == date

  test "leads to a game that goes on from day to day":
    const (slot, first) = (1, 0)
    let folder = newFolder()
    folder.putGame(restore(states.mainMenu).readWorld, slot)
    let game = own_games.play(folder, [], startTargets[restoreItem], ord(competitionsItem),
                           ord(internationalTopic), first, doneTarget, doneTarget, doneTarget,
                           ord(goOnItem), ord(optionsItem), ord(saveItem), yesTarget, doneTarget)
    check game.findPages("Competition Info").len > 0
    check game.findPages("Wednesday 16th July 1997").len > 0
    check game.findPages("Sunday 20th July 1997").len == 1

  test "finds a game in a folder that is typed or gone to":
    let (before, above) = (getCurrentDir(), newFolder())
    fill(above / "start", 14)
    copyDir(folder, above / "start" / "Folder 14" / "game")
    setCurrentDir(above) # as only short names can be typed
    defer: setCurrentDir(before)
    let played = newFolder().play(above, ["nowhere", "start"], begin, cornerTarget,
                                  doneTarget, cornerTarget, previousTarget, nextTarget, nextTarget,
                                  firstRow + 2, firstRow + 1, firstRow, chosenSlot, ord(squadsItem))
    check played.says("There is no folder <nowhere>.")
    check played.says("Parent folder")
    check not played.says(".hidden")
    check played.world.dayOf == date

  test "says so if another program has saved the game":
    let unknown = newFolder()
    writeFile(unknown / "GNDATA1.SVG", "")
    let played = newFolder().play(unknown, [], begin, firstRow, chosenSlot, doneTarget,
                                  doneTarget)
    check played.says("This game was not saved by CM2 95/96 or 96/97")

  test "goes back one step at a time":
    let played = newFolder().play(folder, [], begin, firstRow, doneTarget,
                                  doneTarget, begin, doneTarget)
    check played.world.dayOf.isNone

  test "says what is wrong with a game, and goes on":
    let damaged = folder.copyGame
    let file = damaged / "pldata".nameIn(slot, small.program)
    writeFile(file, readFile(file)[0 .. ^2])
    let own = newFolder()
    let played = own.play(damaged, [], begin, firstRow, chosenSlot, doneTarget,
                          doneTarget)
    check played.says("This saved game is damaged.")
    check not newGameStore(own).isUsed(chosenSlot)

  test "says so when the game has gone from its folder meanwhile":
    check playWithout(folder.copyGame).says("There is no file")

  test "replaces another game only if the player wants that":
    let own = newFolder()
    discard own.play(folder, [], begin, firstRow, chosenSlot, ord(squadsItem))
    let kept = readFile(own.saveOf(chosenSlot))
    writeFile(own.saveOf(chosenSlot), kept & "!")
    let refused = own.play(folder, [], begin, firstRow, chosenSlot, no,
                           doneTarget)
    check refused.says("will be lost forever. Proceed ?")
    check readFile(own.saveOf(chosenSlot)) == kept & "!"
    discard own.play(folder, [], begin, firstRow, chosenSlot, yesTarget,
                     ord(squadsItem))
    check readFile(own.saveOf(chosenSlot)).len == kept.len

  test "replaces an autosave only if the player wants that":
    const other = chosenSlot + 1
    let own = newFolder()
    whileAtHome(folder):
      discard own.playUntilClosed(newAutosave(own / "autosave", pause = DurationZero), [],
                                  [begin, firstRow, chosenSlot, ord(goOnItem)])
    let refused = own.play(folder, [], begin, firstRow, other, no, doneTarget)
    check refused.says("<Autosave of") # as its game has gone on
    check not newGameStore(own).isUsed(other)
    discard own.play(folder, [], begin, firstRow, other, yesTarget, ord(squadsItem))
    check newGameStore(own).isUsed(other)

  test "takes the place of a game that has not gone on without a question":
    let own = newFolder()
    for slot in [chosenSlot, chosenSlot + 1]:
      discard own.play(folder, [], begin, firstRow, slot, ord(squadsItem))
      check newGameStore(own).isUsed(slot)

  test "asks nothing about a game of version 2.81, which lacks little":
    if not oldSmall.isThere: skip()
    else:
      let own = newFolder()
      let played = own.play(saveGame(oldSmall), [], begin, firstRow, chosenSlot,
                            ord(squadsItem))
      check not played.says(inOlderGame)
      check newGameStore(own).isUsed(chosenSlot)

# --- Going on with it ---
# A saved game of the original that goes on in ChampyToo, day by day, against the original that has
# restored the same slot.

const
  beforeMatches = Date(year: 1997, month: 7, day: 22) ## of the person's team
  month = "1998-02" ## of a season that was recorded, in which nobody plays
  afterMatches = Date(year: 1998, month: 2, day: 5)

proc savePlayed(): string =
  ## A folder with a game of the original that somebody plays.
  let program = AnyProgram(format: latest, player: restore(mainMenu, OriginalOptions(
    showsOwnPages: false)))
  result = program.saveGame
  program.player.close

proc saveRecorded(): string =
  ## The same with the game of the season that was recorded.
  let player = restoreFrom(seasonFolder / month)
  let computer = player.computer
  let last = computer.memory.readSlot
  computer.saveSlot(last)
  result = newFolder()
  for file in listStoredFiles() & toSeq(HistoryFile).mapIt($it):
    writeFile(result / file.nameIn(slot), computer.disk.readWritten(file.nameIn(last)))
  player.close

proc restoreByOriginal(folder: string): string =
  ## A snapshot of the original that has just restored this game.
  let program = openGame(latest, folder)
  doAssert program.isInMenu
  result = newFolder() / "restored"
  program.player.save(result)
  program.player.close

proc restoreByChampyToo(folder: string): World =
  ## The game as it comes out of a slot of ChampyToo, with the clubs that the original mixes up.
  let store = newGameStore(newFolder())
  store.keepOther(5, "Small", importGame(
    proc (file: string): string = readFile(folder / file.nameIn(slot)),
    readFile(gameFolder / commentaryFile), Random(), mixesUpClubs = true, keepsWrongYears = true))
  store.restore(5)

proc sharePlan(days: WorldDays) =
  ## Only the main routine of the original makes one for the day, and here it does not run.
  days.hosted.memory.write(waitsForPlayerAt, uint8(days.world.plan.waitsForPlayer))

proc perform(days: WorldDays; year: WorldYear; step: DayStep) =
  ## Let both do a step.
  let today = days.world.game.today.get
  if step in {menuOpens, longGameIsSaved}: return
  let (start, registers) = step.findRoutine(today)
  days.compareStep($step & " on " & $today, start, proc () = year.perform(step), registers)

proc newPlayedYear(days: WorldDays): WorldYear =
  ## With all that the hosted game does by mistake.
  let doors = days.newPhotoDoors
  let host = days.world.newTeamPages(days.display, doors, allBugs).newMatchHost
  newPeople(days.world, days.display, allBugs).newWorldYear(doors, host)

proc playOn(days: WorldDays; lastDay: Date): int =
  ## Let the days go by in both, step by step, and compare the games after each. Returns how many
  ## matches there were.
  let hosted = days.hosted.newOriginalYear(days.hosted.newHostDisplay)
  let own = days.newPlayedYear
  own.goOnAfterStart(isSavedGame = true)
  days.sharePlan
  result = 0
  while days.world.game.today.get < lastDay:
    let (step, today) = (own.nextStep.get, days.world.game.today.get)
    if step == matchesArePlayed:
      days.prepareNotes
      result += days.world.calendar.fixturesOn(today).len
    days.perform(own, step)
    if own.readDay.following(step) == dayEnds:
      days.compareStep("the end of " & $today, proc () = hosted.turnPage(today),
                       proc () = own.goOn(step))
      days.goTo(today.dayAfter) # also the letters that the world shows need it
    else: own.goOn(step)
    days.sharePlan

proc forgetGuests(memory: OriginalMemory) =
  ## The saved game still has the numbers of players who were made up for a match. The import takes
  ## them out.
  template forget(player: var Option[PlayerId]) =
    if player.isSome and int(player.get) >= memory.countPlayers: player = none(PlayerId)
  for id in memory.readGame.clubs.ids:
    var club = memory.readClub(id)
    for member in club.squad.mitems: member.forget
    for shirt in club.shirts.mitems: shirt.wearer.forget
    memory.writeClub(id, club)

proc compareDays(folder: string; lastDay: Date): int =
  ## Returns how many matches there were.
  let world = restoreByChampyToo(folder)
  let days = newWorldDays(restoreByOriginal(folder), proc (memory: OriginalMemory) =
    memory.exchangeClubNames
    memory.forgetGuests, created = world)
  world.random = days.hosted.memory.readRandom
  world.game.dearestTransfer = days.hosted.memory.readGame.dearestTransfer # which it forgets
  result = days.playOn(lastDay)
  check world.game.today == some(lastDay)
  days.close

suite "a game of the original that goes on":
  test "is the same day by day as if the original had restored it":
    discard compareDays(savePlayed(), beforeMatches)

  test "is the same on days of matches":
    if not fileExists(seasonFolder / month): skip()
    else: check compareDays(saveRecorded(), afterMatches) > 5
