## Who comes for a manager that has retired, by the port against the original.

import std/random
import host/[computer, live_game, original, processor]
import original_saves/original_memory
import sim/[games, players]
import eventful_days, forgotten, pairs, player, states, suites

const
  replaceManager = 0x4BE1C'u32
  managersEach = 40

proc varyPlayers(memory: OriginalMemory) =
  ## Let there be many old players with much or little influence. Some lead a team already.
  var random = initRand(8)
  let game = memory.readGame
  for id, original in game.players:
    var player = original
    if random.rand(2) == 0: player.born.year -= random.rand(15)
    player.attributes[influence] = random.rand(1 .. 20)
    if random.rand(5) == 0: player.positions[goalkeeper] = 1
    player.caps = random.rand(90)
    player.nation = game.players[PlayerId(random.rand(game.players.len - 1) div 9)].nation
    memory.writePlayer(id, player)

proc replaceSome(computer: Computer; managers: seq[int]): seq[Note] =
  let memory = computer.memory
  result = @[]
  for number in managers:
    computer.call(replaceManager, {eax: number})
    result.add Note(what: "manager " & $number,
                    result: memory.readBytes(ManagerId(number).placeOf.address, managerTable.size))

proc replaceFirst(computer: Computer): seq[Note] =
  let count = computer.memory.count(managerTable)
  result = @[]
  for number in 0 ..< managersEach: result.add computer.replaceSome(@[number * 7 mod count])

func isAsGood(manager: Manager; player: players.Player): bool =
  ## Can he do at least as much as he could as a player?
  const luck = 1 .. 120
  let talent = player.potential div 5
  manager.motivation - talent - 2 * player.attributes[influence] in luck and
    manager.judgement - talent - 2 * player.attributes[adaptability] in luck

proc checkSkills(path: string) =
  ## Without the original's mistake.
  let port = restoreFrom(path, OriginalOptions(takesShortcuts: true, showsOwnPages: true))
  varyPlayers(port.computer.memory)
  port.perform(proc () = discard port.computer.replaceFirst)
  let game = port.computer.memory.readGame
  var former = 0
  for number in 0 ..< managersEach:
    let manager = game.managers[ManagerId(number * 7 mod game.managers.len)]
    if manager.player.isNone: continue
    inc former
    check manager.isAsGood(game.players[manager.player.get])
  check former > 0
  port.close

suite "who comes for a retired manager":
  for month in ["1997-11", "1998-06"]:
    test "is the original's in " & month:
      let pair = newPair(findState(month), varyPlayers)
      pair.setForgotten
      pair.doBoth(replaceFirst)
      pair.compareEverything
  test "is as good as he was as a player":
    checkSkills(findState("1998-06"))
