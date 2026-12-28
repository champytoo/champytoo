## The search for a match by its date, against the original's.

import std/[os, random, strutils]
import host/[computer, processor]
import host/fixtures_bridge
import original_saves/[game_reader, original_memory]
import sim/games
import pairs, states, suites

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
