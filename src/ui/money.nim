## Amounts of money as text, in pounds.

import std/strutils

type Unit = object
  size: float
  letter: string
  decimals: int

const
  units = [Unit(size: 1), Unit(size: 1e3, letter: "k"), Unit(size: 1e6, letter: "m", decimals: 3),
           Unit(size: 1e9, letter: "B", decimals: 3)]

func describeMoney*(amount: float): string =
  ## With a comma after each three digits, such as `£1,250`.
  "£" & insertSep($int(amount), ',')

func describeAmount*(amount: float): string =
  ## The same, but nothing at all for 0.
  if amount == 0: "" else: describeMoney(amount)

func shortenMoney*(amount: float): string =
  ## In thousands, millions or billions, such as `£1.25m`.
  var unit = units[0]
  for candidate in units:
    if amount >= candidate.size: unit = candidate
  let whole = int(amount / unit.size)
  result = "£" & $whole
  if unit.decimals > 0:
    let rest = int((amount - float(whole) * unit.size) / (unit.size / 1000))
    result.add ("." & align($rest, unit.decimals, '0')).strip(leading = false, chars = {'0'})
        .strip(leading = false, chars = {'.'})
  result.add unit.letter

func describePrice*(amount: float): string =
  ## What someone costs, in short.
  if amount == 0: "Free" else: shortenMoney(amount)
