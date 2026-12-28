## A saved game of the original that goes on in the port, day by day, against the original that has
## restored the same slot.

import std/[options, os, sequtils]
import host/[computer, disk, live_calendar, live_clubs, live_facts, live_game, live_players,
             original, original_year_office, page_display, processor, slot_storage]
import io/official_files
import mode/football_year
import offices/[own_backstage, own_match_day, own_people, own_year_office]
import creations, other_programs, states, suites, world_days
import original_saves/[addresses, imported_games, original_memory, random_reader,
                       stored_games]
import sim/contests
import world/game_store
import world/worlds except Player
from player import close, computer, gameFolder, newFolder

const
  beforeMatches = Date(year: 1997, month: 7, day: 22) ## of the person's team
  month = "1998-02" ## of a season that was recorded, in which nobody plays
  afterMatches = Date(year: 1998, month: 2, day: 5)
  mistakes = {forgottenPrime, ignoredSkills, markedExchanges, wrongDayForUnder21,
              overflowingDemands}
    ## that the hosted game keeps too
  waitsForPlayerAt = 0xA44961'u32.listed
  routines = { ## of the original, and what they get in `eax`
    awardsOfMonthAreGiven: (0x29CC0'u32, 0), awardsOfMonthAreShown: (0x291BC'u32, 0),
    competitionsGoOn: (0x31EE0'u32, 0), clubsLiveOn: (0x7B000'u32, 0),
    playersLiveOn: (0x62984'u32, 0), boardsDecide: (0x508E8'u32, 0),
    nextMatchesAreTold: (0x43874'u32, 0), countriesNameSquads: (0x4C400'u32, 0),
    clubsLookForPlayers: (0x7BB28'u32, 0), squadsAreChecked: (0x4C400'u32, 1),
    matchesArePlayed: (0x53290'u32, 0), tablesAreOrdered: (0x6A028'u32, 0),
    talksGoOn: (0x7C590'u32, 0)}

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

proc restoreByPort(folder: string): World =
  ## The game as it comes out of a slot of the port, with the clubs that the original mixes up.
  let store = newGameStore(newFolder())
  store.put(5, "Small", importGame(
    proc (file: string): string = readFile(folder / file.nameIn(slot)),
    readFile(gameFolder / commentaryFile), Random(), mixesUpClubs = true, keepsWrongYears = true))
  store.restore(5)

proc sharePlan(days: WorldDays) =
  ## Only the main routine of the original makes one for the day, and here it does not run.
  days.hosted.memory.write(waitsForPlayerAt, uint8(days.world.plan.waitsForPlayer))

proc perform(days: WorldDays; office: OwnYearOffice; step: DayStep) =
  ## Let both do a step.
  let today = days.world.game.today.get
  if step in {menuOpens, longGameIsSaved}: return
  for (known, routine) in routines:
    if known == step:
      days.compareStep($step & " on " & $today, routine[0], proc () = office.perform(step),
                       @[(eax, routine[1])])
      return
  doAssert step in {matchesAreMoved, moreMatchesAreMoved}, $step
  days.compareStep($step & " on " & $today, 0x44414'u32, proc () = office.perform(step),
                   @[(eax, today.day), (edx, today.month), (ebx, today.year - firstYear)])

proc newOffice(days: WorldDays): OwnYearOffice =
  ## With all that the hosted game does by mistake.
  let doors = days.newPhotoDoors
  let backstage = days.world.newBackstage(days.display, doors)
  backstage.mistakes = {low(OldMistake) .. high(OldMistake)}
  backstage.overflowsDemands = true
  let matches = days.world.newMatchDay(days.display, backstage, doors,
                                       mistakes = backstage.mistakes, callsLateCupTied = true)
  newPeople(days.world, days.display, mistakes).newYearOffice(doors, matches)

proc playOn(days: WorldDays; lastDay: Date): int =
  ## Let the days go by in both, step by step, and compare the games after each. Returns how many
  ## matches there were.
  let hosted = days.hosted.newYearOffice(days.hosted.newHostDisplay)
  let own = days.newOffice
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
  let world = restoreByPort(folder)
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
