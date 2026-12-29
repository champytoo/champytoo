## Amounts of money are written as in the original.

import std/strutils
import host/[computer, processor]
import io/texts
import original_saves/original_memory
import sim/clubs/finances
import ui/wording
import player, states, suites

const
  otherPound = "œ" ## the fonts have the sign in two places
  describePriceAt = 0x1D970'u32 ## of an amount on the stack; returns where the text is
  roundDownAt = 0x1DA5C'u32 ## of an amount on the stack; leaves the result in its place
  stepsToRound = [100.0, 1e3, 1e4, 2.5e4, 1e5, 2.5e5, 1e6, 1e7, 5e7, 2e8, 5e8]
  mostSteps = 60
  someAmounts = [0.0, 1, 100, 999, 1000, 1500, 9999, 25_000, 99_999, 100_000, 999_999, 1_000_000,
             1_000_999, 1_001_000, 1_010_000, 1_050_000, 1_200_000, 1_250_000, 2_345_678,
             10_000_000, 12_500_000, 999_999_999, 1_000_000_000, 1_050_000_000, 0.5, 1234.75]

proc describe(player: Player; amount: float): string =
  ## What the original writes for an amount.
  let found = new string
  player.perform(proc () =
    let halves = cast[array[2, int32]](amount)
    let place = player.computer.call(describePriceAt, noRegisters, int(halves[0]), int(halves[1]))
    found[] = player.computer.memory.readText(uint32(place)).decode)
  found[].replace(otherPound, "£")

proc roundAll(player: Player; someAmounts: seq[float]): seq[float] =
  ## What the original makes of each amount.
  let found = new seq[float]
  player.perform(proc () =
    for amount in someAmounts:
      let halves = cast[array[2, int32]](amount)
      let computer = player.computer
      computer.call(roundDownAt, noRegisters, int(halves[0]), int(halves[1]))
      found[].add computer.memory.read(computer.processor[esp] - uint32(sizeof(float)), float64))
  found[]

suite "money":
  test "is shortened as in the original":
    let player = restore(mainMenu)
    for amount in someAmounts: check describePrice(amount) == player.describe(amount)

  test "is rounded down as in the original":
    # Amounts on a step too, and next to it, where a fraction could make the difference.
    var someAmounts: seq[float]
    for step in stepsToRound:
      for count in 0 .. mostSteps:
        for more in [0.0, 1, step / 2, step - 1]: someAmounts.add float(count) * step + more
    let rounded = restore(mainMenu).roundAll(someAmounts)
    for i, amount in someAmounts:
      checkpoint $amount
      check roundDown(amount) == rounded[i]
