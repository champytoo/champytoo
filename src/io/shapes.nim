## What the values in a file look like, so that a later version of the program still understands
## them: it finds each field, and each value of an enum, by its name.

import std/[enumutils, options, typetraits]
import ../sim/[lists, name_book]
import counts, renamed_fields

type
  ShapeKind* = enum
    wholeNumber, fraction, words
    choice, choices ## one value of an enum, or any number of them
    maybe ## something that can be missing
    row ## any number of the same
    group ## several things with names
  Shape* = object
    kind*: ShapeKind
    names*: seq[string] ## of the values of an enum, or of what is in a group
    parts*: seq[Shape] ## what is in a group; for `maybe` and `row` only the one thing
  Match* = object
    ## Where the names of a shape from a file are in the program.
    places*: seq[int] ## of each name; below 0 if it is not known any more
    parts*: seq[Match]

func namesOf[T: enum](kind: typedesc[T]): seq[string] =
  result = @[]
  for value in kind: result.add value.symbolName

template isByEnum*(T: typedesc): bool =
  ## Is it an array that has something for each value of an enum?
  when T is array: typeof(low(T)) is enum else: false

func shapeOf*[T](sample: T): Shape =
  ## What all values of a type look like.
  when T is NameBook: result = shapeOf(sample.names) # it can find the rest itself
  elif T is enum: result = Shape(kind: choice, names: namesOf(T))
  elif T is set: result = Shape(kind: choices, names: namesOf(elementType(sample)))
  elif T is SomeInteger | bool | AnyId: result = Shape(kind: wholeNumber)
  elif T is float: result = Shape(kind: fraction)
  elif T is string: result = Shape(kind: words)
  elif T is Option: result = Shape(kind: maybe, parts: @[shapeOf(default(typeof(sample.get)))])
  elif isByEnum(T):
    result = Shape(kind: group, names: namesOf(typeof(low(T))))
    for item in sample: result.parts.add shapeOf(item)
  elif T is seq | array: result = Shape(kind: row, parts: @[shapeOf(default(elementType(sample)))])
  else:
    result = Shape(kind: group)
    for name, field in fieldPairs(sample):
      result.names.add name
      result.parts.add shapeOf(field)

func match*(stored, own: Shape): Match =
  ## Find what was stored among what the program has now. What is not there any more is left out,
  ## but what is there has to be of the same kind.
  if stored.kind != own.kind:
    raise newException(StoredError, "there is " & $stored.kind & " where " & $own.kind & " belongs")
  result = Match()
  case own.kind
  of wholeNumber, fraction, words: discard
  of choice, choices:
    for name in stored.names: result.places.add own.names.find(name)
  of maybe, row: result.parts.add match(stored.parts[0], own.parts[0])
  of group:
    for i, name in stored.names:
      let place = own.names.find(name.currentName)
      result.places.add place
      result.parts.add(if place < 0: Match() else: match(stored.parts[i], own.parts[place]))
