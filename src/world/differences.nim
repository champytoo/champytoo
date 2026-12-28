## What is not the same in two worlds, or in any two things of the same kind.

import std/[options, strutils]
import ../sim/[lists, name_book]

const tolerance = 1e-9 ## of a number with a fraction, as others may reckon with more digits

func isClose(one, other: float): bool = abs(one - other) <= tolerance * max(abs(one), abs(other))

func describe[T](one, other: T): string = ": " & $one & " is not " & $other

func findDifference*[T](one, other: T): string =
  ## Where the first thing is that differs, and how, such as `.game.players[7].wage: 500.0 is not
  ## 450.0`. Empty if there is none.
  template compare(name: string; mine, others: untyped) =
    let difference = findDifference(mine, others)
    if difference != "": return name & difference
  template compareItems(mine, others: untyped) {.used.} = # by some types only
    if mine.len != others.len: return ".len" & describe(mine.len, others.len)
    for place, item in mine: compare("[" & $place & "]", item, others[place])
  when T is NameBook: compare(".names", one.names, other.names)
  elif T is List: compareItems(one.items, other.items)
  elif T is Option:
    if one.isSome != other.isSome: return describe(one.isSome, other.isSome)
    if one.isSome: compare("", one.get, other.get)
  elif T is seq | array: compareItems(one, other)
  elif T is ref: compare("", one[], other[])
  elif T is object | tuple:
    for name, mine, others in fieldPairs(one, other): compare("." & name, mine, others)
  elif T is float:
    if not isClose(one, other): return describe(one, other)
  elif T is string:
    if one != other: return describe(one.escape, other.escape)
  else:
    if one != other: return describe(one, other)
  ""
