## The matches of each day of the season, read out of the original's memory.

import std/options
import ../sim/[calendar, fixtures, lists]
import guest_memory, layout

type FixtureRecord {.packed.} = object
  ## The highest bits of each number mean something else.
  competition, round: int8
  home, away: int16
  unknown6: array[8, uint8]

const
  sheetsAt = 0x1F3AA0'u32.listed ## for each day and month, the number of its sheet, or below 0
  monthsOfDay = 13
  fixturesAt = 0x97F6A4'u32.listed ## the sheets, one after the other
  sheetSize = 0x695'u32
  countAt = 0x693'u32 ## in a sheet
  clubBits = 0xFFF

func readClub(number: int16): ClubId = ClubId(number and clubBits)

func readSmall(number: int8): int =
  ## A number from -64 to 63 in the lower seven bits.
  let small = int(number and 0x7F)
  if small < 64: small else: small - 128

func readFixtures*(memory: GuestMemory; date: Date; club: Option[ClubId]): seq[Fixture] =
  ## The matches of a day, all or those of one club. The calendar has room for one season, so the
  ## year does not matter.
  let sheet = memory.read(sheetsAt + uint32(2 * (date.day * monthsOfDay + date.month)), int16)
  if sheet < 0: return
  let start = fixturesAt + uint32(sheet) * sheetSize
  let count = max(0, int(memory.read(start + countAt, int16)))
  let records = memory.view(start, count, FixtureRecord)
  for i in 0 ..< count:
    let (home, away) = (records[i].home.readClub, records[i].away.readClub)
    if club.isNone or club.get in [home, away]:
      result.add Fixture(place: i, competition: CompetitionId(records[i].competition.readSmall),
                         round: records[i].round.readSmall, home: home, away: away)
