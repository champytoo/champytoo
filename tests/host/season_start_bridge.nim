## The start of a season by the port's rules, in the place of the original's: the calendar, and what
## players, managers and teams begin with.
##
## The original also read the career of each player from its file and added the new season, but it
## never wrote that back. It is left out.

import std/options
import mode/national_squads
import original_saves/[addresses, original_memory]
import sim/[calendar, games, season_start]
import ui/[display, months]
import computer, live_game, live_random, national_squads_bridge, processor, stand_ins

const
  startSeasonAt* = 0x46B38'u32
  headingAt = 0x8BC9A0'u32.listed
  yearAt = 0xA4496F'u32.listed
  seasonAt = 0xA44975'u32.listed ## the year in which it began
  unknownFlagAt = 0xA44971'u32.listed
  dayCountAt = 0xA3AF7A'u32.listed
  # The weekday of each date: a row for each day, with a column for each month.
  (weekdaysAt, columnsPerDay) = (0x8BC5D0'u32.listed, 13)
  # What was planned for the last season: lists that are empty, lists of what is none, and counts.
  emptied = [(0x97F6A4'u32.listed, 0x7B69C), (0x562C60'u32.listed, 0x5140),
             (0xA3AF2E'u32.listed, 2), (0xA3AF36'u32.listed, 2), (dayCountAt, 2),
             (unknownFlagAt, 1)]
  voided = [(0x1F3AA0'u32.listed, 0x340), (0x10E070'u32.listed, 0x900)]
  none = 0xFF
  # In the records:
  cupBars = (0x8D'u32, 50) ## of a player: whether each competition lets him play
  secondPoints = (0x23'u32, 4) ## of a manager
  (formAt, formMatches) = (0x99'u32, 10) ## of a team
  unknownCounts = [(0xD9'u32, 1), (0x124'u32, 1)] ## of a team
  (accountsAt, lastAccountsAt, accountsSize) = (0x273'u32, 0x2C3'u32, 80) ## of a team
  # The bar that shows how far it is.
  stepsAt = 0xA06EE8'u32.listed
  stepsDoneAt = 0xA06D50'u32.listed
  steps = 22
  stepsPerList = 5
  showProgressAt = 0x184E4'u32
  daysToFirstMatch = 10 ## as countries see it who name a squad now

proc clear(memory: OriginalMemory; start: Address; part: (uint32, int)) =
  zeroMem(memory.place(start + part[0], part[1]), part[1])

proc showProgress(computer: Computer; number, count: int) =
  ## One more of a list is done. The bar grows only now and then.
  let rest = count - (if count mod stepsPerList == 0: 1 else: 0)
  if number mod (rest div stepsPerList) == 0:
    computer.call(showProgressAt, {eax: number, edx: count})

proc showTitle(computer: Computer; display: Display; season: int) =
  let memory = computer.memory
  display.showBusy(Message(heading: memory.readText(headingAt),
                           text: "Season " & describeSeason(season), isLine: true))
  memory.write(stepsAt, int32(steps))
  memory.write(stepsDoneAt, 0'i32)

proc clearPlans(memory: OriginalMemory) =
  for (start, size) in emptied: memory.clear(start, (0'u32, size))
  for (start, size) in voided:
    for number in 0 ..< size: memory.write(start + Address(number), uint8(none))

iterator daysOfSeason(today: Date): Date =
  ## Each day from today up to the one before the next season.
  const (lastMonth, lastDay) = (7, 16)
  var date = today
  while true:
    yield date
    date = date.dayAfter
    if (date.month, date.day) == (lastMonth, lastDay): break

proc writeCalendar(memory: OriginalMemory; today: Date) =
  for date in daysOfSeason(today):
    memory.write(weekdaysAt + Address(columnsPerDay * date.day + date.month),
                 uint8(ord(date.weekday) + 1))

proc preparePlayers(computer: Computer) =
  let memory = computer.memory
  let count = memory.countPlayers
  var random = memory.readRandom
  for number in 0 ..< count:
    let id = PlayerId(number)
    var player = memory.readPlayer(id)
    player.beginSeason(random)
    memory.writePlayer(id, player)
    memory.clear(id.placeOf.address, cupBars)
    computer.showProgress(number, count)
  memory.writeRandom(random)

proc prepareManagers(computer: Computer) =
  let memory = computer.memory
  let count = memory.countManagers
  for number in 0 ..< count:
    let id = ManagerId(number)
    var manager = memory.readManager(id)
    manager.points = 0
    memory.writeManager(id, manager)
    memory.clear(id.placeOf.address, secondPoints)
    computer.showProgress(number, count)

proc prepareTeam(memory: OriginalMemory; id: ClubId; formPerMatch: int) =
  let start = id.placeOf.address
  var club = memory.readClub(id) # which another may have changed that named its squad
  club.beginSeason(formPerMatch)
  memory.writeClub(id, club)
  for number in 0 ..< formMatches:
    memory.write(start + formAt + Address(number), int8(-formPerMatch))
  for count in unknownCounts: memory.clear(start, count)
  memory.writeBytes(start + lastAccountsAt, memory.readBytes(start + accountsAt, accountsSize))
  memory.clear(start, (accountsAt, accountsSize))

proc prepareTeams(computer: Computer; associations: LiveAssociations) =
  let memory = computer.memory
  let game = memory.readGame
  for id in game.clubs.ids:
    memory.prepareTeam(id, game.formPerMatch(id))
    if game.callsUpAtOnce(id):
      associations.meet: # and nobody is told
        associations.callUp(Matches(team: id, country: id, count: 1, days: daysToFirstMatch),
                            squad = "")
    computer.showProgress(int(id), game.clubs.len)

proc startSeason(computer: Computer; display: Display; associations: LiveAssociations) =
  let memory = computer.memory
  memory.write(seasonAt, memory.read(yearAt, uint8))
  var game: Game
  memory.readFacts(game)
  computer.showTitle(display, game.season)
  memory.clearPlans
  memory.writeCalendar(game.today.get)
  computer.preparePlayers
  computer.prepareManagers
  computer.prepareTeams(associations)
  computer.call(showProgressAt, {eax: 0, edx: 0})

proc startSeasons*(computer: Computer; display: Display; associations: LiveAssociations) =
  ## Take over from now on.
  computer.standInFor(startSeasonAt, proc (computer: Computer; registers: Registers) =
    computer.startSeason(display, associations))
