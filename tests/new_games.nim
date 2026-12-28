## New games, created by the original, by the port in the original's memory, or without the
## original.

import std/options
import host/[computer, disk, hosted_world, live_game, original_shelf, processor]
import mode/game_shelf
import original_saves/[addresses, original_memory]
import sim/games except Player
import sim/[bugs, lists]
import creations, differences, forgotten, known_runs, pairs, states
from lone_days import allMistakes
from player import Player, close, computer, gameFolder, perform
import world/creation
from world/worlds import Random

type Loading = tuple[routine: Address, slot, mode: int]

const
  slot* = 1
  stepCountAt = 0xA06EE8'u32.listed ## The original divides by it to show how far loading is.
  stepsForNew = 0x7B'i32
  loadings: array[LoadingStep, seq[Loading]] = [
    @[(0x37238'u32, 0, 1)], @[(0x38294'u32, 0, 1), (0x37238'u32, 0, 2)], @[(0x39B80'u32, 0, 1)],
    @[(0x3B0E4'u32, 0, 1)], @[(0x3BC1C'u32, 0, 0)], @[(0x3BD60'u32, slot, 0)],
    @[(0x3BEEC'u32, slot, 0)], @[(0x3C078'u32, slot, 0), (0x3C10C'u32, slot, 0)],
    @[(0x3C770'u32, slot, 0)], @[(0x3C9AC'u32, 0, 0)],
    @[(0x46014'u32, 0, 0)]]

proc findDifferentHistory(pair: Pair; step: LoadingStep): string =
  ## The name of a history that the two have written in different ways, or "". When the game has
  ## begun, managers have already lost players: it has the numbers of their names, and several names
  ## can be the same.
  for name in ["mchfax", "clhist", "plhist", "mghist"]:
    let file = name & $slot & ".s16"
    if step == beginGame and name == "mghist": continue
    let written = pair.port.computer.disk.readWritten(file)
    note(written)
    if pair.original.computer.disk.readWritten(file) != written: return file
  ""

proc begin*(computer: Computer; shelf: GameShelf; leagues: set[Country]) =
  ## All that comes before the first step.
  shelf.beginStart
  shelf.readShared
  shelf.keepLeagues(leagues)
  shelf.choose(some(SlotNumber(slot)))
  shelf.beginLoading(isNew = true)
  computer.memory.write(stepCountAt, stepsForNew)

proc create(player: Player; step: LoadingStep) =
  ## Do a step by the original's own routines.
  let computer = player.computer
  player.perform(proc () =
    for (routine, slot, mode) in loadings[step]: computer.call(routine, {eax: slot, edx: mode}))

proc keepSome(memory: OriginalMemory) =
  ## Let clubs keep players of whom nobody knows when they came. There is none in the files.
  for id in memory.readGame.players.ids:
    var player = memory.readPlayer(id)
    if player.joined.isSome or int(id) mod 5 != 0: continue
    player.transferStatus = keptByClub
    memory.writePlayer(id, player)

proc begin*(player: Player; keptBugs: set[Bug]) =
  ## Do the last step by the port.
  let shelf = player.computer.newShelf(keptBugs)
  player.perform(proc () =
    shelf.load(SlotNumber(slot), beginGame)
    shelf.endStart)

proc findDifferentWorld*(player: Player; leagues: set[Country]; random: Random;
                        mistakes = allMistakes): string =
  ## What is not the same in a game that has begun with some luck and in one without the original.
  let world = create(NewWorld(leagues: leagues, random: random, mistakes: mistakes,
                              readOfficial: openOfficial(gameFolder)))
  findDifference(player.computer.readWorld, world)

proc forgetNamelessTransfer(pair: Pair) =
  ## If nobody in the database has the name of the dearest player, the port notes no transfer, and
  ## the original one of a player without a name.
  if pair.isAlone: return
  if pair.port.computer.memory.readGame.dearestTransfer.date.isNone:
    pair.original.computer.memory.writeDearestTransfer(FeeRecord())

proc findDifferenceInLoading*(pair: Pair; leagues: set[Country]; last: LoadingStep): string =
  ## Create a game in both ways up to a step, and tell what differs first, or "".
  for player in pair.players:
    let computer = player.computer
    let shelf = computer.newShelf(pageBugs)
    player.perform(proc () = computer.begin(shelf, leagues))
  let shelf = pair.port.computer.newShelf(pageBugs)
  result = ""
  for step in loadCompetitions .. last:
    if step == beginGame:
      for player in pair.players: player.computer.memory.keepSome
    if not pair.isAlone: pair.original.create(step)
    let next = step
    pair.port.perform(proc () = shelf.load(SlotNumber(slot), next))
    if step == loadPlayers: pair.forgetNamelessTransfer
    if step == loadCompetitions: continue # The original does most of it once more with the teams.
    result = pair.findDifference(hasBegun = step == beginGame)
    if result != "": return $step & ": " & result
    if step >= loadCommentary: result = pair.findDifferentHistory(step)
    if result != "": return

proc newStartingPair*(): Pair =
  ## Two who have just started the program.
  result = newPair(starting)
  result.setForgotten
