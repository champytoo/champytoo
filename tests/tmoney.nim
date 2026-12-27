## Amounts of money are written as in the original.

import std/[strutils, unittest]
import host/[computer, guest_memory]
import io/texts
import ui/money
import player, states

const
  otherPound = "\u009C" ## the fonts have the sign in two places
  describePriceAt = 0x1D970'u32 ## of an amount on the stack; returns where the text is
  amounts = [0.0, 1, 100, 999, 1000, 1500, 9999, 25_000, 99_999, 100_000, 999_999, 1_000_000,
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

suite "money":
  test "is shortened as in the original":
    let player = restore(mainMenu)
    for amount in amounts: check describePrice(amount) == player.describe(amount)
