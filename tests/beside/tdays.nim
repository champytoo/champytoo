## Days that pass without a human manager, and what lies ahead, against the original.

import std/[hashes, options, os, random, strutils]
import helpers/[match_days, pairs, player, states, suites, walks, years]
import host/[addresses, computer, devices, fixtures_bridge, live_game, processor]
import original_saves/[game_reader, original_memory]
import sim/teams/team_kinds
import play/days/football_year except Player
import sim/games except Player

# --- Days ---
# Days that pass without a human manager, by ChampyToo's rules and by the original's: the same has
# to happen in all of the game.

const
  dayCount = 3 ## enough for matches, transfers and new players in August
  busyMonths = ["1997-08", "1997-10", "1998-03"] ## as recorded by `season`

proc drawPointerAnew(player: Player) =
  ## The original looks after the pointer whenever it asks how good a club is, and ChampyToo does
  ## not. Do it now in both, so that the same part of the screen was drawn on last.
  let computer = player.computer
  player.perform(proc () =
    for routine in [hidePointerAt, showPointerAt]: computer.call(routine, noRegisters))

suite "days without a human manager":
  for month in busyMonths:
    test "go as in the original from " & month:
      let path = stateFolder / "season" / month
      if fileExists(path):
        let pair = newPair(path)
        pair.clearUnknowns
        for player in [pair.original, pair.ours]:
          player.playDays(dayCount)
          player.drawPointerAnew
        pair.compareEverything(scratch = timesOfDay)
      else: skip()

# --- The main routine ---
# The course of the days against the original's main routine. `tcompetitions.nim` has what
# each kind of day brings.

func date(day, month, year: int): Date = Date(day: day, month: month, year: year)

proc notePages(player: Player): ref seq[Hash] =
  ## What the page looks like whenever a match is settled, but for the pointer of the mouse.
  let pages = new seq[Hash]
  player.computer.addStep(settleMatchAt, proc (computer: Computer) =
    pages[].add hash(computer.memory.readBytes(pagePixelsAt, sizeof(Picture))))
  pages

suite "the course of the days":
  test "is the original's at the end of a month":
    let pair = newPair(seasonFolder / "1997-09", proc (memory: OriginalMemory) =
      memory.write(todayAt[0], 30'u8)
      memory.appoint(chelsea, 0))
    let pages = [pair.original.notePages, pair.ours.notePages]
    pair.goThroughDays(clicks = 12)
    check pages[0][].len > 0 and pages[0][] == pages[1][]
    pair.compareEverything(timesOfDay & awardScratch)

  test "stops after a quiet week, and saves a game that was not saved for long":
    let pair = newPair(seasonFolder / "1998-07", proc (memory: OriginalMemory) =
      memory.leadArsenal
      for i, part in [10'u8, 6, 98]: memory.write(lastSavedAt[i], part))
    pair.goToDay(date(12, 7, 1998))
    pair.compareEverything(timesOfDay & awardScratch)

  test "stops ten days before a match of a country":
    let pair = newPair(seasonFolder / "1997-09", proc (memory: OriginalMemory) =
      memory.write(todayAt[0], 30'u8)
      memory.appoint(memory.readGame.findTeam("England").get, 0))
    pair.goToDay(date(2, 10, 1997))
    pair.compareEverything(timesOfDay & awardScratch)

# --- The search for a match ---
# The search for a match by its date, against the original's.

const
  dateAt = 0x4F00000'u32 ## where the original has nothing: the day, the month and the year
  someMonth = stateFolder / "season" / "1998-03" ## with a season's matches of all kinds
  searchCount = 20_000
  anything = -1
  startYear = 97
  mostRounds = 12

proc drawSearch(random: var Rand; game: Game): array[7, int] =
  ## What to ask for, mostly as the original does: few searches care for much.
  proc drawChoice(random: var Rand; most: int): int =
    if random.rand(3) > 0: anything else: random.rand(most)
  [random.drawChoice(1), random.drawChoice(1), random.drawChoice(1),
   random.drawChoice(game.competitions.len - 1), random.drawChoice(mostRounds),
   random.sample([1, 1, anything]), random.rand(1)]

proc drawDate(random: var Rand): array[3, uint8] =
  ## A day of the season, sometimes the first or the last.
  let month = random.rand(1 .. 12)
  let day = if month == 7: random.rand(10 .. 20) else: random.rand(1 .. 28)
  [uint8(day), uint8(month), uint8(startYear + (if month < 7 or (month == 7 and day < 16): 1
                                                 else: 0))]

proc searchAll(computer: Computer): seq[Note] =
  ## The answers to made-up searches, and the dates that these end at.
  let memory = computer.memory
  let game = memory.readGame
  var random = initRand(1)
  result = @[]
  for i in 1 .. searchCount:
    let club = if i mod 4 == 0: anything else: random.rand(game.clubs.len - 1)
    let (search, date) = (random.drawSearch(game), random.drawDate)
    for part, value in date: memory.write(dateAt + uint32(part), value)
    let answer = computer.call(findNextFixtureAt, {eax: int(dateAt), edx: int(dateAt) + 1,
                                                   ebx: int(dateAt) + 2, ecx: club},
                               search[0], search[1], search[2], search[3], search[4], search[5],
                               search[6])
    result.add Note(what: "club $1, search $2, from $3".format(club, search, date),
                    result: $(answer and 0xFFFF) & " " & memory.readBytes(dateAt, 3))

proc compareSearches(pair: Pair) =
  pair.doBoth(searchAll)
  pair.compareEverything

suite "the search for a match":
  test "finds what the original does":
    newPair(matchDay).compareSearches

  test "finds the same later in a season":
    if fileExists(someMonth): newPair(someMonth).compareSearches
    else: skip()
