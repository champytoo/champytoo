## Lets the original do in the invented game what `invented_rules.nim` asks for, and records it for
## `tinventedrules.nim` once the port does the same.
##
##     CM9798=work/invented tools/bin/nim c -r tests/rules_beside.nim
##
## The folder needs the invented game and the original's program: see `tinventedseason.nim`.

import std/[options, os, strutils]
import host/[computer, live_game, processor]
import invented_rules, new_worlds, recordings, world_days
import original_saves/[addresses, original_memory]
import sim/matches/injuring
import world/worlds except Player
from folders import gameFolder
from invented/invented_game import isInvented

const
  (findLevelAt, injureAt, completeAt) = (0x8A9A0'u32, 0x65420'u32, 0x49138'u32)
  settingUpAt = 0xA44965'u32.listed
  chance = -1 ## instead of the number of an injury

proc injure(computer: Computer; id: PlayerId; accident: Accident) =
  let injury = if accident.injury.isSome: ord(accident.injury.get) else: chance
  let (area, more) = if accident.days.isSome: accident.days.get
                     else: (least: ord(accident.area), spread: ord(accident.isInMatch))
  computer.call(injureAt, {eax: int(id), edx: area, ebx: injury, ecx: more})

proc perform(computer: Computer; world: World; rule: InventedRule; part: int) =
  ## Let the original do it.
  for id in world.playersIn(part):
    case rule
    of seemingLevels:
      var player = computer.memory.readPlayer(id)
      player.level = int(computer.call(findLevelAt, {eax: int(id)}) and 0xFFFF)
      computer.memory.writePlayer(id, player)
    of accidents: computer.injure(id, accidentOf(id, part))
    of unknownFacts: computer.call(completeAt, {eax: int(id)})

proc begin(days: WorldDays; rule: InventedRule; part: int) =
  ## Change the same in both.
  let world = days.world
  days.goTo(dayOf(part))
  world.change(rule, part)
  let memory = days.hosted.memory
  memory.write(settingUpAt, uint8(isNewGame(part)))
  for id in world.playersIn(part): memory.writePlayer(id, world.game.players[id])

proc record(rule: InventedRule) =
  let days = newWorldDays(NewGame(leagues: ruleLeagues, luck: usualLuck))
  var recording = newRecording(ruleLeagues, usualLuck, gameFolder)
  for part in parts:
    days.begin(rule, part)
    days.hosted.perform(days.world, rule, part)
    days.world.perform(rule, part)
    days.compareWorlds("$1, part $2".format(rule, part))
    recording.add(days.world)
  days.close
  createDir(ruleRecordings)
  recording.write(ruleRecordings / $rule)

doAssert gameFolder.isInvented, "only what the original does in an invented game is recorded"
for rule in InventedRule:
  record(rule)
  echo rule
