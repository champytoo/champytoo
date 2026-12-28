## Days of matches that a person sees something of, in a world and in the original alone.

import known_runs, lucky_display, match_days, mended_slips, states, walks, world_days
import host/[clock, computer, live_game]
import original_saves/original_memory
import sim/teams/squads

proc showOn*(days: WorldDays; watch: Watch) =
  ## Let something else see all pages of the world from now on.
  days.screen.watch = watch
  days.display = days.screen.newLuckyDisplay(days.world)

proc newWatchedDays*(path: string; prepare: proc (memory: OriginalMemory) = nil;
                     watch: Watch = nil): WorldDays =
  ## Both in the state of a snapshot, which `prepare` may change. A `watch` sees all pages of the
  ## world.
  result = newWorldDays(path, proc (memory: OriginalMemory) =
    memory.lengthenDash
    memory.shareFamilyNames
    memory.write(leaveAloneAt, 1'u8)
    if prepare != nil: prepare(memory))
  if not isAlone(): result.hosted.tellNamesakesApart
  for computer in [result.hosted, result.screen]: computer.clock.setStep(matchStep)
  if watch != nil: result.showOn(watch)

proc healArsenal*(memory: OriginalMemory) =
  ## Let everybody be able to play.
  for id in memory.readClub(arsenal).squadPlayers:
    var player = memory.readPlayer(id)
    player.daysInjured = 0
    memory.writePlayer(id, player)
