## How good players seem to the port, against the original's answers.

import std/[options, random, strutils]
import host/[computer, live_game, processor]
import original_saves/[addresses, original_memory]
import sim/[games, impression]
import forgotten, pairs, states, suites
from player import computer, perform

const
  findLevelAt = 0x8A9A0'u32
  todayAt = [0xA4496C'u32, 0xA4496E]
  days = [(20, 7), (15, 7), (16, 7), (3, 2), (30, 6), (1, 12)] ## with their months

proc varyPlayers(memory: OriginalMemory) =
  ## Every place and age, and anything that a player can be good at.
  var random = initRand(5)
  let game = memory.readGame
  for id, original in game.players:
    var player = original
    if random.rand(1) == 0:
      for fit in player.positions.mitems: fit = Fit(random.rand(2))
      for fit in player.sides.mitems: fit = Fit(random.rand(2))
    if random.rand(1) == 0:
      player.born = Date(day: random.rand(1 .. 28), month: random.rand(1 .. 12),
                         year: game.today.get.year - random.rand(16 .. 40))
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
      let found = game.seemingLevel(player, {noPrime, skippedSkills})
      if found != expected:
        raise newException(Mismatch, "player $1 on day $2 of month $3: $4, not $5".format(
          id, day, month, found, expected))

func rateAt(age: int; keeps = false; isGoalkeeper = false): int =
  ## How good somebody seems who is only different by his age.
  let game = Game(today: some(Date(day: 1, month: 6, year: 1998)), season: 1997, usualRating: 690)
  var player = Player(reputation: 100, potential: 100,
                      born: Date(day: 1, month: 1, year: 1998 - age))
  for skill in player.attributes.mitems: skill = 13 # so that he is well within both limits
  player.positions[if isGoalkeeper: goalkeeper else: midfielder] = 2
  game.seemingLevel(player, if keeps: {noPrime} else: {})

proc compareLevels(pair: Pair) =
  pair.setForgotten
  let computer = pair.original.computer
  pair.original.perform(proc () = computer.compareLevels)
  pair.close

suite "how good players seem":
  test "is the same as in the original":
    compareLevels(newPair(matchDay, varyPlayers))

  test "gets less in the best years, and not all at once":
    for (isGoalkeeper, first, last) in [(false, 26, 31), (true, 28, 32)]:
      for age in first ..< last:
        check rateAt(age, isGoalkeeper = isGoalkeeper) >
          rateAt(age + 1, isGoalkeeper = isGoalkeeper)
    check rateAt(27) > rateAt(27, keeps = true)

  test "forgets the best years if it is to":
    check rateAt(27, keeps = true) == rateAt(29, keeps = true)

  test "counts stamina and pace, and what a midfielder needs":
    let game = Game(today: some(Date(day: 1, month: 6, year: 1998)), season: 1997, usualRating: 690)
    proc rate(position: Position; strong: set[Attribute]; misjudged: set[Misjudgement]): int =
      var player = Player(reputation: 100, potential: 100, born: Date(day: 1, month: 1, year: 1970))
      for attribute, skill in player.attributes.mpairs:
        skill = if attribute in strong: 20 else: 10
      player.positions[position] = 2
      game.seemingLevel(player, misjudged)
    for (position, attributes) in [
        (midfielder, {stamina, pace, passing, tackling, creativity, positioning}),
        (defender, {stamina, pace}), (attacker, {stamina, pace})]:
      for attribute in attributes:
        check rate(position, {attribute}, {}) > rate(position, {}, {})
        check rate(position, {attribute}, {skippedSkills}) == rate(position, {}, {skippedSkills})
