## Small numbers that stand for all that is in a world: one for each kind of value, such as the
## wages of all players. If anything of that kind is another, so is the number, but for one time in
## 256. What differs in a game soon makes other things differ too, so it is still found a day or two
## later.

import std/options
import io/stored_values
import sim/[lists, name_book]
import world/worlds

type Mark* = uint8

func addPlaces(places: var seq[string]; shape: Shape; name: string) =
  case shape.kind
  of wholeNumber, fraction, words, choice, choices: places.add name
  of maybe, row: # how many there are, and what they are
    places.add name & (if shape.kind == row: ".len" else: "?")
    places.addPlaces(shape.parts[0], if shape.kind == row: name & "[]" else: name)
  of group:
    for i, part in shape.parts: places.addPlaces(part, name & "." & shape.names[i])

func listPlaces*(): seq[string] =
  ## What each mark stands for, such as `.game.players.items[].wage`.
  result.addPlaces(shapeOf(World()[]), "")

func countPlaces[T](kind: typedesc[T]): int =
  ## How many marks a type has.
  var places: seq[string]
  places.addPlaces(shapeOf(default(T)), "")
  places.len

func mix(mark: var uint64; number: uint64) =
  mark = (mark xor number) * 0x9E3779B97F4A7C15'u64
  mark = mark xor (mark shr 29)

func mix[T](marks: var seq[uint64]; place: var int; value: T)

func mixItems[T](marks: var seq[uint64]; place: var int; items: openArray[T]) =
  ## All items have the same marks.
  const size = countPlaces(T)
  let first = place
  for item in items:
    place = first
    marks.mix(place, item)
  place = first + size

func mix[T](marks: var seq[uint64]; place: var int; value: T) =
  ## Change the marks for a value, from this place on, and go to the place behind them. It goes
  ## through the value in the same order as `addPlaces` through its shape.
  when T is NameBook: marks.mix(place, value.names)
  elif isByEnum(T) or T is (object and not (List | Option)) or T is tuple:
    when T is array:
      for item in value: marks.mix(place, item)
    else:
      for field in fields(value): marks.mix(place, field)
  elif T is List: marks.mix(place, value.items)
  elif T is Option:
    mix(marks[place], uint64(value.isSome))
    inc place
    if value.isSome: marks.mixItems(place, [value.get])
    else: marks.mixItems(place, default(array[0, typeof(value.get)]))
  elif T is seq | array:
    # The original has fewer places for competitions, and so have the recorded games.
    let count = when T is array: (if value.len == mostCompetitions: mostInOriginal else: value.len)
                else: value.len
    mix(marks[place], uint64(count))
    inc place
    marks.mixItems(place, value.toOpenArray(low(value), low(value) + count - 1))
  else:
    when T is string:
      mix(marks[place], uint64(value.len))
      for letter in value: mix(marks[place], uint64(ord(letter)))
    elif T is float: # the last digits may be others where another compiler reckons
      mix(marks[place], uint64(cast[uint32](float32(value))))
    elif T is set:
      for item in value: mix(marks[place], uint64(ord(item)))
      mix(marks[place], uint64(value.card))
    else: mix(marks[place], cast[uint64](int64(value)))
    inc place

func markAll*(world: World): seq[Mark] =
  ## The marks of a world, in the order of `listPlaces`.
  const count = countPlaces(typeof(World()[]))
  var marks = newSeq[uint64](count)
  var place = 0
  marks.mix(place, world[])
  result = @[]
  for mark in marks: result.add Mark(mark shr 56)
