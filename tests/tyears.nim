## The course of the days against the original's main routine. `tdayplans.nim` has what
## each kind of day brings.

import std/[hashes, options, os]
import play/days/football_year except Player
import original_saves/[addresses, original_memory]
import sim/teams/team_names
import host/[computer, graphics_card, live_game]
import match_days, pairs, player, states, suites, walks, years

const
  todayAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  lastSavedAt = [0xA44974'u32.listed, 0xA44968'u32.listed, 0xA44967'u32.listed]
  settleMatch = 0x2401C'u32

func date(day, month, year: int): Date = Date(day: day, month: month, year: year)

proc notePages(player: Player): ref seq[Hash] =
  ## What the page looks like whenever a match is settled, but for the pointer of the mouse.
  let pages = new seq[Hash]
  player.computer.addStep(settleMatch, proc (computer: Computer) =
    pages[].add hash(computer.memory.readBytes(pageAt, sizeof(Picture))))
  pages

suite "the course of the days":
  test "is the original's at the end of a month":
    let pair = newPair(seasonFolder / "1997-09", proc (memory: OriginalMemory) =
      memory.write(todayAt[0], 30'u8)
      memory.appoint(chelsea, 0))
    let pages = [pair.original.notePages, pair.port.notePages]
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
