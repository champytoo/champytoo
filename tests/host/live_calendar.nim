## The date and what goes with it, in the memory of the original.

import original_saves/[addresses, game_reader, original_memory]
import sim/[football_year, games]

const
  firstYear* = 1900 ## that years are counted from
  todayAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed] ## day, month, year
  lastSavedAt = [0xA44974'u32.listed, 0xA44968'u32.listed, 0xA44967'u32.listed]
  weekdayAt = 0xA44970'u32.listed ## 1 is Sunday
  daysPlayedAt = 0xA3AF7A'u32.listed

func readDate(memory: OriginalMemory; places: array[3, Address]): Date =
  func part(number: int): int = int(memory.read(places[number], uint8))
  Date(day: part(0), month: part(1), year: firstYear + part(2))

func readYearDay*(memory: OriginalMemory): YearDay =
  ## What decides about a day, without who plays and what was planned for it.
  var game: Game
  memory.readFacts(game)
  result = YearDay(today: game.today.get, lastTurn: game.lastTurn.get(game.today.get),
                   lastSaved: memory.readDate(lastSavedAt), isCloseSeason: game.isCloseSeason)
  for country, league in game.leagues:
    if league.isPlayed: result.leagues.incl country

proc beginDay*(memory: OriginalMemory; date: Date) =
  ## It is the day after the last one now.
  for i, part in [date.day, date.month, date.year - firstYear]:
    memory.write(todayAt[i], uint8(part))
  memory.write(weekdayAt, memory.read(weekdayAt, uint8) mod 7 + 1)
  memory.write(daysPlayedAt, memory.read(daysPlayedAt, int16) + 1)
