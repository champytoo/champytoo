## How players come into the game and get hurt by the port's rules, against the original's.

import std/[os, random]
import host/[computer, live_game, processor]
import original_saves/[addresses, original_memory]
import sim/[games, named_values]
import sim/players/injuries
import forgotten, pairs, states, suites

const
  begin = 0x4AD28'u32
  injure = 0x65420'u32
  playersAt = 0x1F3DE0'u32.listed
  playerSize = 0x168
  randomAt = 0xF6ED8'u32.listed
  chance = -1
  patientTimes = 30 ## for what happens to one of them now and then
  injuryTimes = 6
  seasonState = seasonFolder / "1998-02"

proc newBeginningPair(path: string): Pair =
  result = newPair(path)
  result.setForgotten

proc noteEffect(computer: Computer; id: PlayerId; what: string): Note =
  let start = playersAt + uint32(int(id) * playerSize)
  Note(what: what & " of player " & $id,
       result: computer.memory.readBytes(start, playerSize) &
         computer.memory.readBytes(randomAt, 4))

proc vary(game: Game; player: var Player; random: var Rand) =
  ## Let him be somebody whom the rules treat in another way.
  if random.rand(2) == 0: player.reputation = 0
  if random.rand(1) == 0: player.isInjuryKnown = false
  if random.rand(1) == 0: player.attributes[injuryProneness] = random.rand(1 .. 80)
  if random.rand(2) == 0: player.born.year = random.rand(1955 .. 1981)
  if random.rand(3) == 0: player.caps = random.rand(30)
  if random.rand(3) == 0: player.weakSpot = noInjury.after(random.rand(1 .. ord(high(Injury))))
  if random.rand(9) == 0:
    player.club = random.sample([game.freeTransfer, game.schoolboy, game.retired, game.nonLeague])

proc beginAll(computer: Computer): seq[Note] =
  let memory = computer.memory
  let game = memory.readGame
  var random = initRand(7)
  result = @[]
  for id in game.players.ids:
    var player = memory.readPlayer(id)
    let isPatient = player.secondName in ["Shearer", "Parkinson", "Anderton", "Grant", "Dicks"]
    if int(id) mod 4 != 0 and not isPatient: continue
    if isPatient: player.isInjuryKnown = false else: game.vary(player, random)
    memory.writePlayer(id, player)
    for time in 1 .. (if isPatient: patientTimes else: 1):
      if isPatient: memory.writePlayer(id, player)
      computer.call(begin, {eax: int(id), edx: random.rand(1)})
      result.add computer.noteEffect(id, "the beginning")

proc injureAnybody(computer: Computer; id: PlayerId; random: var Rand) =
  ## By chance, or with a certain injury.
  let injury = if random.rand(3) == 0: random.rand(1 .. ord(high(Injury))) else: chance
  computer.call(injure, {eax: int(id), edx: random.rand(1), ebx: injury, ecx: random.rand(1)})

proc injureForLong(computer: Computer; id: PlayerId; random: var Rand) =
  ## For a certain time, after which many never recover.
  computer.call(injure, {eax: int(id), edx: random.rand(200 .. 250),
                         ebx: random.rand(1 .. ord(high(Injury))), ecx: random.rand(100 .. 250)})

proc injureMany(computer: Computer): seq[Note] =
  let memory = computer.memory
  let game = memory.readGame
  var random = initRand(8)
  result = @[]
  for id in game.players.ids:
    var player = memory.readPlayer(id)
    game.vary(player, random)
    # Few can become as good as somebody like this, so that the search for one takes long.
    if random.rand(2) == 0:
      player.ability = random.rand(150 .. 185)
      player.potential = 190
    memory.writePlayer(id, player)
    computer.injureAnybody(id, random)
    result.add computer.noteEffect(id, "an injury")
    for time in 1 .. injuryTimes:
      computer.injureForLong(id, random)
      result.add computer.noteEffect(id, "a long injury")

suite "how players come into the game":
  test "is the original's on the first day":
    let pair = newBeginningPair(mainMenu.makePath)
    pair.doBoth(beginAll)
    pair.compareEverything
  test "is the original's in the middle of a season":
    if fileExists(seasonState):
      let pair = newBeginningPair(seasonState)
      pair.doBoth(beginAll)
      pair.compareEverything

suite "how players get hurt":
  test "is the original's for any injury":
    for path in [matchDay.makePath, seasonState]:
      if not fileExists(path): continue
      let pair = newPair(path)
      pair.doBoth(injureMany)
      pair.compareEverything
