## Other days and seasons than those of the snapshots.

import std/options
import host/live_fixtures
import original_saves/[addresses, game_reader, original_memory]
import sim/season_days
import sim/games except Player

export season_days

const
  todayAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  weekdayAt = 0xA44970'u32.listed ## 1 is Sunday
  seasonAt = 0xA44975'u32.listed
  isSilentAt = 0xA4495F'u32.listed ## Is no news told? A recorded season can have it.
  firstYear* = 1900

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
