## How good players seem to the port, against the original's answers.

import std/[random, strutils]
import host/[computer, guest_memory, layout, live_game, processor]
import sim/[games, impression]
import forgotten, pairs, states, suites
from player import computer, perform

const
  findLevelAt = 0x8A9A0'u32
  todayAt = [0xA4496C'u32, 0xA4496E]
  days = [(20, 7), (15, 7), (16, 7), (3, 2), (30, 6), (1, 12)] ## with their months

proc varyPlayers(memory: GuestMemory) =
  ## Every place, and anything that a player can be good at.
  var random = initRand(5)
  for id, original in memory.readGame.players:
    var player = original
    if random.rand(1) == 0:
      for fit in player.positions.mitems: fit = Fit(random.rand(2))
      for fit in player.sides.mitems: fit = Fit(random.rand(2))
    for attribute in Attribute:
      if random.rand(3) == 0: player.attributes[attribute] = random.rand(1 .. 20)
    for season in [addr player.domesticSeason, addr player.europeanSeason]:
      season.games = random.rand(20)
      season.ratingSum = random.rand(4 * season.games .. 9 * season.games)
    memory.writePlayer(id, player)

proc compareLevels(computer: Computer) =
  for (day, month) in days:
    for i, number in [day, month]: computer.memory.write(todayAt[i].listed, uint8(number))
    let game = computer.memory.readGame
    for id, player in game.players:
      let expected = int(computer.call(findLevelAt, {eax: int(id)}) and 0xFFFF)
      let found = game.seemingLevel(player)
      if found != expected:
        raise newException(Mismatch, "player $1 on day $2 of month $3: $4, not $5".format(
          id, day, month, found, expected))

proc compareLevels(pair: Pair) =
  pair.setForgotten
  let computer = pair.original.computer
  pair.original.perform(proc () = computer.compareLevels)
  pair.close

suite "how good players seem":
  test "is the same as in the original":
    compareLevels(newPair(matchDay, varyPlayers))
