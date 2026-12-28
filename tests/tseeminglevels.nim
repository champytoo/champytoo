## How good players seem to the port where the original gets it wrong. `timpression.nim` compares
## the rest with the original's answers.
##
## Needs nothing of the original.

import std/options
import sim/games
import sim/transfers/impression
import suites

func rateAt(age: int; keeps = false; isGoalkeeper = false): int =
  ## How good somebody seems who is only different by his age.
  let game = Game(today: some(Date(day: 1, month: 6, year: 1998)), season: 1997, usualRating: 690)
  var player = Player(reputation: 100, potential: 100,
                      born: Date(day: 1, month: 1, year: 1998 - age))
  for skill in player.attributes.mitems: skill = 13 # so that he is well within both limits
  player.positions[if isGoalkeeper: goalkeeper else: midfielder] = 2
  game.seemingLevel(player, if keeps: {noPrime} else: {})

suite "how good players seem in the port alone":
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
