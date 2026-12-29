## Amounts of money as text, in pounds.

import std/strutils
import languages

const (thousand, million, billion) = (1e3, 1e6, 1e9)

func describeMoney*(amount: float): string =
  ## With a comma after each three digits, such as `£1,250`.
  "£" & insertSep($int(amount), ',')

func describeAmount*(amount: float): string =
  ## The same, but nothing at all for 0.
  if amount == 0: "" else: describeMoney(amount)

func countIn(amount, unit: float): string =
  ## How many millions or billions an amount is, with up to three decimals.
  let whole = int(amount / unit)
  let rest = int((amount - float(whole) * unit) / (unit / 1000))
  ($whole & "." & align($rest, 3, '0')).strip(leading = false, chars = {'0'})
    .strip(leading = false, chars = {'.'})

func shortenMoney*(amount: float): string =
  ## In thousands, millions or billions, such as `£1.25m`.
  if amount >= billion: tr("£{amount}B", context = "billions", amount = amount.countIn(billion))
  elif amount >= million: tr("£{amount}m", context = "millions", amount = amount.countIn(million))
  elif amount >= thousand:
    tr("£{amount}k", context = "thousands", amount = int(amount / thousand))
  else: "£" & $int(amount)

func describePrice*(amount: float): string =
  ## What someone costs, in short.
  if amount == 0: tr("Free", context = "what a player costs") else: shortenMoney(amount)
