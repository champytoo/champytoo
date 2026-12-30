## Values of any type as bytes, with what they look like in front for later versions.

import std/[enumutils, options, strbasics, typetraits]
import ../sim/[lists, name_book]
import bytes, records

export StoredError

# --- Shapes ---
# What the values in a file look like, so that a later version of the program still understands
# them: it finds each field, and each value of an enum, by its name. So a name is a promise.
# `docs/CONTRIBUTING.md` says how to add, rename or remove one.

const formerNames = [("whim", "personality"), ("clubTune", "clubAdaptation"),
                     ("nationalTune", "nationalAdaptation")]
  ## What fields, and values of enums, were called in files of earlier versions, and what they are
  ## called now. Whoever renames one again changes the present name in its old line too.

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

  Stored*[T] = object
    ## A value as the bytes that a file has of it. That takes far less room, for things of which
    ## there are thousands and at which somebody looks now and then. Nobody changes the bytes, so
    ## copies of a world share them, and so does whoever writes them to a file.
    bytes: ref string
  StoredRow*[T] = object
    ## The same for many values, one after the other. More can be added, but none changes. They take
    ## less room together, as the program gets memory for each large thing in whole pages.
    places: seq[tuple[piece, start, size: int32]] ## where each of them is
    full: seq[ref string] ## pieces to which nothing is added any more, so copies share them
    last: string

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
  elif T is Stored: result = shapeOf(default(T.T))
  elif T is StoredRow: result = Shape(kind: row, parts: @[shapeOf(default(T.T))])
  elif isByEnum(T):
    result = Shape(kind: group, names: namesOf(typeof(low(T))))
    for item in sample: result.parts.add shapeOf(item)
  elif T is seq | array: result = Shape(kind: row, parts: @[shapeOf(default(elementType(sample)))])
  else:
    result = Shape(kind: group)
    for name, field in fieldPairs(sample):
      result.names.add name
      result.parts.add shapeOf(field)

func presentName*(name: string): string =
  ## What something is called now that had this name.
  for (former, present) in formerNames:
    if name == former: return present
  name

func findPlace(names: seq[string]; stored: string): int =
  ## Where a name from a file is among those of now, or below 0 if nothing is called so any more.
  result = names.find(stored)
  if result < 0: result = names.find(stored.presentName)

func match*(stored, own: Shape): Match =
  ## Find what was stored among what the program has now. What is not there any more is left out,
  ## but what is there has to be of the same kind.
  if stored.kind != own.kind:
    raise newException(StoredError, "there is " & $stored.kind & " where " & $own.kind & " belongs")
  result = Match()
  case own.kind
  of wholeNumber, fraction, words: discard
  of choice, choices:
    for name in stored.names: result.places.add own.names.findPlace(name)
  of maybe, row: result.parts.add match(stored.parts[0], own.parts[0])
  of group:
    for i, name in stored.names:
      let place = own.names.findPlace(name)
      result.places.add place
      result.parts.add(if place < 0: Match() else: match(stored.parts[i], own.parts[place]))

# --- Pieces ---
# What is stored can come in pieces: others may have some of them too, and memory for many large
# ones of the same size is easier to find again than for one that is larger each time.

type StoredData* = object
  pieces: seq[ref string]
  last: ByteWriter ## what comes after them

const
  leastShared = 1000 ## bytes; it is quicker to copy less
  usualSize = 1_000_000 ## of a piece
  pieceRoom = usualSize + usualSize div 20 ## as it only ends behind a whole value

func addPiece(data: var StoredData; bytes: sink string) =
  let piece = new string
  piece[] = bytes
  data.pieces.add piece

func closePiece(data: var StoredData) =
  if data.last.len > 0: data.addPiece(data.last.takeData)

func share(data: var StoredData; piece: ref string) =
  if piece[].len < leastShared: data.last.putBytes piece[]
  else:
    data.closePiece
    data.pieces.add piece

iterator inParts*(data: StoredData; size: Positive): string =
  ## All of it from the beginning to the end, so many bytes at a time.
  var part = newStringOfCap(size)
  for piece in data.pieces:
    var start = 0
    while start < piece[].len:
      let next = min(start + size - part.len, piece[].len)
      part.add piece[].toOpenArray(start, next - 1)
      start = next
      if part.len == size:
        yield part
        part.setLen(0)
  if part.len > 0: yield part

func len*(data: StoredData): int =
  result = 0
  for piece in data.pieces: result += piece[].len

func join(data: StoredData): string =
  result = newStringOfCap(data.len)
  for piece in data.pieces: result.add piece[]

# --- Values ---

const
  mostMemory = 1 shl 31 ## in bytes, for all that is in a file
  deepest = 40 ## so many things can be within each other

func put[T](data: var StoredData; value: T) =
  when T is NameBook: data.put value.names
  elif T is enum: data.last.putCount ord(value) - ord(low(T))
  elif T is set:
    data.last.putCount value.card
    for item in value: data.put item
  elif T is SomeInteger | bool | AnyId:
    let number = int(value)
    data.last.putCount(if number < 0: 2 * -(number + 1) + 1 else: 2 * number)
  elif T is float: data.last.putNumber value
  elif T is string:
    data.last.putCount value.len
    data.last.putBytes value
  elif T is Option:
    data.put value.isSome
    if value.isSome: data.put value.get
  elif T is Stored: data.share(value.bytes)
  elif T is StoredRow:
    data.last.putCount value.places.len
    for piece in value.full: data.share(piece)
    data.last.putBytes value.last
  elif T is seq | array:
    when not isByEnum(T): data.last.putCount value.len
    for item in value:
      data.put item
      if data.last.len >= usualSize: data.closePiece
  else:
    for field in fields(value): data.put field

func takeNumber(cursor: var Cursor): int =
  ## A number below 0 is counted from -1 on. Whether it is one says if the count is odd.
  let count = cursor.takeCount
  if count mod 2 == 0: count div 2 else: -(count div 2) - 1

func takeLength(cursor: var Cursor; size = 0): int =
  ## How many things follow. Each takes a byte at least, and needs memory of this size. A file that
  ## was made up could ask for more than any computer has.
  result = cursor.takeCount
  if result > cursor.left: raise newException(StoredError, "the data end too soon")
  cursor.needed += result * size
  if cursor.needed > mostMemory: raise newException(StoredError, "there is too much of it")

func takeText(cursor: var Cursor): string = cursor.takeBytes(cursor.takeCount)

func takeFraction(cursor: var Cursor): float = cursor.takeBytes(sizeof(result)).read(0, float)

func putShape(data: var StoredData; shape: Shape) =
  data.put shape.kind
  data.put shape.names
  data.last.putCount shape.parts.len
  for part in shape.parts: data.putShape part

func takePlace(cursor: var Cursor; count: int): int =
  ## The place of a value among so many.
  result = cursor.takeCount
  if result >= count: raise newException(StoredError, "there is a value that cannot be")

func isWhole(shape: Shape): bool =
  ## Does it have what its kind needs?
  case shape.kind
  of wholeNumber, fraction, words, choice, choices: shape.parts.len == 0
  of maybe, row: shape.parts.len == 1
  of group: shape.parts.len == shape.names.len and shape.parts.len > 0

func takeShape(cursor: var Cursor; depth = 0): Shape =
  if depth > deepest: raise newException(StoredError, "too much is within something else")
  result.kind = cursor.takeCount.meaning(ShapeKind)
  for _ in 1 .. cursor.takeLength(sizeof(string)): result.names.add cursor.takeText
  for _ in 1 .. cursor.takeLength(sizeof(Shape)): result.parts.add cursor.takeShape(depth + 1)
  if not result.isWhole: raise newException(StoredError, "a part is missing")

func skip(cursor: var Cursor; shape: Shape) =
  ## Go past something that the program has no use for any more.
  case shape.kind
  of wholeNumber, choice: discard cursor.takeCount
  of fraction: discard cursor.takeFraction
  of words: discard cursor.takeText
  of choices:
    for _ in 1 .. cursor.takeLength: discard cursor.takeCount
  of maybe:
    if cursor.takeNumber != 0: cursor.skip(shape.parts[0])
  of row:
    for _ in 1 .. cursor.takeLength: cursor.skip(shape.parts[0])
  of group:
    for part in shape.parts: cursor.skip(part)

func takeChoice[T: enum](cursor: var Cursor; stored: Shape; match: Match; value: var T) =
  let number = cursor.takePlace(stored.names.len)
  if match.places[number] < 0:
    raise newException(StoredError, "nothing is called " & stored.names[number] & " any more")
  value = low(T).after(match.places[number])

func takeWhole[T: SomeInteger | AnyId](cursor: var Cursor; value: var T) =
  type Plain = distinctBase(T)
  let number = cursor.takeNumber
  if number < int(low(Plain)) or number > int(high(Plain)):
    raise newException(StoredError, "a number cannot be " & $number)
  value = T(number)

func take[T](cursor: var Cursor; stored: Shape; match: Match; value: var T)
func inBytes*[T](value: T): Stored[T]
func add*[T](row: var StoredRow[T]; value: T)

func takeGroup[T](cursor: var Cursor; stored: Shape; match: Match; value: var T) =
  ## Each part goes where its name is now. What has no name in the file stays as it is.
  for i, part in stored.parts:
    let wanted = match.places[i]
    if wanted < 0: cursor.skip(part)
    var place = 0
    for field in fields(value):
      if place == wanted: cursor.take(part, match.parts[i], field)
      inc place

func takeRow[T](cursor: var Cursor; stored: Shape; match: Match; value: var T) =
  let count = cursor.takeLength(when T is seq[Stored]: sizeof(elementType(value).T)
                                elif T is seq: sizeof(elementType(value))
                                else: 0)
  when T is seq: value.setLen(count)
  for i in 0 ..< count:
    if i < value.len: cursor.take(stored.parts[0], match.parts[0], value[low(value) + i])
    else: cursor.skip(stored.parts[0])

func take[T](cursor: var Cursor; stored: Shape; match: Match; value: var T) =
  when T is NameBook:
    var names: typeof(value.names)
    cursor.take(stored, match, names)
    for name in names: value.note name
  elif T is enum: cursor.takeChoice(stored, match, value)
  elif T is set:
    value = {}
    for _ in 1 .. cursor.takeLength: # without what the program does not have any more
      let place = match.places[cursor.takePlace(stored.names.len)]
      if place >= 0: value.incl low(elementType(value)).after(place)
  elif T is bool: value = cursor.takeNumber != 0
  elif T is SomeInteger | AnyId: cursor.takeWhole(value)
  elif T is float: value = cursor.takeFraction
  elif T is string: value = cursor.takeText
  elif T is Option:
    if cursor.takeNumber == 0:
      reset value
      return
    var item: typeof(value.get)
    cursor.take(stored.parts[0], match.parts[0], item)
    value = some(item)
  elif T is Stored:
    var item: T.T
    cursor.take(stored, match, item)
    value = item.inBytes
  elif T is StoredRow:
    value = default(T)
    for _ in 1 .. cursor.takeLength(sizeof(T.T)):
      var item: T.T
      cursor.take(stored.parts[0], match.parts[0], item)
      value.add item
  elif isByEnum(T):
    for i, part in stored.parts:
      if match.places[i] < 0: cursor.skip(part)
      else: cursor.take(part, match.parts[i], value[low(T).after(match.places[i])])
  elif T is seq | array: cursor.takeRow(stored, match, value)
  else: cursor.takeGroup(stored, match, value)

func toPieces*[T](value: T): StoredData =
  ## What a value looks like, and then the value.
  result.last = newByteWriter(pieceRoom)
  result.putShape shapeOf(value)
  result.put value
  result.closePiece
  reset result.last # which had room for more

func toStored*[T](value: T): string = value.toPieces.join
  ## The same in one piece.

func readStored*[T](data: sink string; value: var T) =
  ## The same back. What the data do not have stays as it is.
  var cursor = Cursor(data: data)
  let shape = cursor.takeShape
  cursor.take(shape, match(shape, shapeOf(value)), value)
  if cursor.left > 0: raise newException(StoredError, "there is more than there should be")

# --- Values kept as bytes ---

func `==`*[T](one, other: Stored[T]): bool =
  one.bytes == other.bytes or one.bytes[] == other.bytes[]

func bytesOf[T](value: T): string =
  var data = StoredData()
  data.put value
  data.closePiece
  data.join # which has no room for more

func inBytes*[T](value: T): Stored[T] =
  ## The value as it can be kept with little room.
  result.bytes = new string
  result.bytes[] = value.bytesOf

func readBytes[T](bytes: sink string; value: var T) =
  const
    shape = shapeOf(default(T))
    match = match(shape, shape)
  var cursor = Cursor(data: bytes)
  cursor.take(shape, match, value)

func value*[T](stored: Stored[T]): T =
  ## The value as it was.
  result = default(T)
  stored.bytes[].readBytes(result)

func len*[T](row: StoredRow[T]): int = row.places.len

func add*[T](row: var StoredRow[T]; value: T) =
  const pieceSize = 1 shl 16
  let bytes = value.bytesOf
  if row.last.len > 0 and row.last.len + bytes.len > pieceSize:
    row.full.add new string
    row.full[^1][] = row.last
    row.last.setLen(0)
  if row.last.len == 0: row.last = newStringOfCap(pieceSize)
  row.places.add (int32(row.full.len), int32(row.last.len), int32(bytes.len))
  row.last.add bytes

func `[]`*[T](row: StoredRow[T]; number: int): T =
  let (piece, start, size) = row.places[number]
  let part = int(start) ..< int(start) + int(size)
  result = default(T)
  readBytes(if piece < row.full.len: row.full[piece][][part] else: row.last[part], result)

iterator items*[T](row: StoredRow[T]): T =
  for number in 0 ..< row.len: yield row[number]

func `==`*[T](one, other: StoredRow[T]): bool = one.bytesOf == other.bytesOf
