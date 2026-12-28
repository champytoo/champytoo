## The end of a season in a world, against the original.

import std/[options, os]
import original_saves/[addresses, original_memory]
import host/[computer, processor, stand_ins]
import offices/[own_people, own_season_end]
import io/game_files
import sim/games except Player
import sim/players
import ui/game_fonts
import known_runs, quiet_display, season_ends, spare_record, states, suites, world_days
from player import computer, gameFolder
from walks import appoint, brentford, chelsea

const
  endSeason = 0x46F38'u32
  planAllSquads = 0x48504'u32 ## at the end of it, which takes long: `tworldclubs` has it
  (printRetired, isPrinted) = (0x4785F'u32, 0x47864'u32)
    ## Between these the original prints who retires, where nobody ever sees it.
  showProgress = 0x184E4'u32 ## a bar, which a world does not need
  (playsEngland, playsScotland) = (0xA448FB'u32.listed, 0xA448FC'u32.listed)
  oldMistakes = {forgottenPrime, ignoredSkills, strangersSkills, overflowingDemands,
                 mistakenRetirement}

proc varyAll(memory: OriginalMemory; seasonsBegun: int) =
  ## Let much happen to everybody, and two people more lead a club.
  memory.varyPlayers
  memory.varyManagers(seasonsBegun)
  memory.varyClubs
  memory.appoint(chelsea, 0)
  memory.appoint(brentford, 1)

proc compareEnd(month: string; prepare: proc (memory: OriginalMemory)): int =
  ## Returns how many pages there were.
  let days = newWorldDays(seasonFolder / month, proc (memory: OriginalMemory) =
    memory.clearSpareRecord
    memory.prepare)
  for routine in [showProgress, planAllSquads]:
    days.hosted.standInFor(routine, proc (computer: Computer; registers: Registers): int32 = 0)
  days.hosted.onReaching(printRetired, proc (computer: Computer) =
    computer.processor[eip] = isPrinted.listed)
  let people = newPeople(days.world, days.display, oldMistakes)
  result = days.compareStep("the end of the season", endSeason, proc () = people.letYearPass)
  days.close

func isAsGood(manager: Manager; player: players.Player): bool =
  ## Can he do at least as much as he could as a player?
  const luck = 1 .. 120
  let talent = player.potential div 5
  manager.motivation - talent - 2 * player.attributes[influence] in luck and
    manager.judgement - talent - 2 * player.attributes[adaptability] in luck

proc checkSkills(month: string) =
  ## Let players become managers without the original's mistake.
  let start = restoreFrom(seasonFolder / month)
  start.computer.memory.varyPlayers
  start.computer.memory.varyManagers(seasonsBegun = 3)
  let world = start.readWorld
  var managers: List[PlayerId, Option[ManagerId]]
  for player in world.game.players.items: managers.add player.manager
  world.newPeople(newQuietDisplay(openGameFiles(gameFolder).readGameFonts.measure)).endSeason
  var newManagers = 0
  for id, player in world.game.players:
    if player.manager.isNone or player.manager == managers[id]: continue
    inc newManagers
    check world.game.managers[player.manager.get].isAsGood(player)
  check newManagers > 0

suite "the end of a season in a world":
  comparedTest "is that of the original":
    check compareEnd("1998-06", proc (memory: OriginalMemory) =
      memory.varyAll(seasonsBegun = 3)) > 0
  comparedTest "is that of the original with the leagues of Scotland and not of England":
    check compareEnd("1997-11", proc (memory: OriginalMemory) =
      memory.varyAll(seasonsBegun = 1) # with people who lead clubs of England
      memory.write(playsEngland, 0'u8)
      memory.write(playsScotland, 1'u8)) > 0
  test "makes managers of players who are as good as they were":
    checkSkills("1998-06")
