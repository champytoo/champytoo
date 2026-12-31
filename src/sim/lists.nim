## Lists that go by a number of their own kind, the values of enums, and sorting like the original.

import std/[hashes, math, options]

# --- Lists ---
# Lists whose items go by a number of their own kind, so that nobody looks up a club by the number
# of a player.

const
  mostCompetitions* = 100 ## that the books of clubs and players have places for
  mostInOriginal* = 50 ## the same in the files and the memory of the original

type
  ClubId* = distinct int32
  PlayerId* = distinct int32
  ManagerId* = distinct int32
  HumanId* = distinct int32
  CompetitionId* = distinct int32
  AnyId* = ClubId | PlayerId | ManagerId | HumanId | CompetitionId
  List*[Id, T] = object
    ## All items of a kind.
    items*: seq[T]

func `==`*(one, other: ClubId): bool {.borrow.}
func `==`*(one, other: PlayerId): bool {.borrow.}
func `==`*(one, other: ManagerId): bool {.borrow.}
func `==`*(one, other: HumanId): bool {.borrow.}
func `==`*(one, other: CompetitionId): bool {.borrow.}

func `$`*(id: AnyId): string = $int(id)

func hash*(id: AnyId): Hash = hash(int(id))

func `[]`*[Id, T](list: List[Id, T]; id: Id): lent T = list.items[int(id)]

func `[]`*[Id, T](list: var List[Id, T]; id: Id): var T = list.items[int(id)]

func `[]=`*[Id, T](list: var List[Id, T]; id: Id; item: sink T) = list.items[int(id)] = item

func len*[Id, T](list: List[Id, T]): int = list.items.len

func add*[Id, T](list: var List[Id, T]; item: sink T) = list.items.add item

func grow*[Id, T](list: var List[Id, T]; count, room: int) =
  ## Make a long list longer. If it has to move for that, it gets `room` for so many more: a `seq`
  ## alone would take half as much again.
  if list.items.capacity < count:
    var items = newSeqOfCap[T](count + room)
    for item in list.items.mitems: items.add move(item)
    list.items = items
  list.items.setLen(count)

iterator ids*[Id, T](list: List[Id, T]): Id =
  ## The number of each item, in order.
  for i in 0 ..< list.items.len: yield Id(i)

iterator pairs*[Id, T](list: List[Id, T]): (Id, lent T) =
  for i in 0 ..< list.items.len: yield (Id(i), list.items[i])

# --- Named values ---
# From one named value to another, and from a number to the value that has it.
#
# The compiler refuses `Color(number)` in all other modules (`AnyEnumConv` in `config.nims`), so
# that each place says what it does: go on to the next, take the one with a number, or draw one
# (`pick` in `random.nim`). Numbers in files are for `src/io/records.nim`, those of buttons for
# `src/ui/controls.nim`.

template withNumber(T, number: untyped): untyped =
  ## The one place where it is done, for all.
  {.push warning[AnyEnumConv]: off.}
  let value = T(number)
  {.pop.}
  value

func after*[T: enum](value: T; steps: int): T = T.withNumber(ord(value) + steps)
  ## The value that comes so many places after another one. There has to be one.

func turned*[T: enum | bool](value: T; steps: int): T =
  ## The same in a circle: the first one comes after the last. Negative steps go back.
  T.withNumber(floorMod(ord(value) + steps, ord(high(T)) + 1))

func turned*[T: enum](value: T; step: int; choices: set[T]): T =
  ## The same by one place, forward or back, to the next one of these choices. There has to be one.
  result = value.turned(step)
  while result notin choices: result = result.turned(step)

func numbered*[T: enum](values: typedesc[T]; number: int): Option[T] =
  ## The value with a number, where the first has 0. None if there are not so many.
  if number in ord(low(T)) .. ord(high(T)): some(T.withNumber(number)) else: none(T)

# --- Swap sorting ---
# Put a list in order the way the original does it.
#
# That decides which one of two equals comes first, and so what the player sees.

func sortBySwapping*[T](list: var openArray[T];
                        isBefore: proc (one, other: T): bool {.noSideEffect.};
                        wanted = int.high) =
  ## `isBefore` tells whether one has to come before another. If only the first ones are `wanted` of
  ## a long list, the others stay in disorder, but nothing is lost: it can be sorted further later.
  for i in 0 ..< min(wanted, list.high):
    for j in i + 1 .. list.high:
      if isBefore(list[j], list[i]): swap(list[i], list[j])

func sortByWorth*[T, W](list: var openArray[T]; worths: seq[W]) =
  ## The same order by what each item of the list is worth, the highest first. Each worth has to be
  ## worked out only once for that, and by somebody who can look at the whole game: a routine for
  ## `isBefore` that did so would keep a copy of it.
  var worths = worths
  for i in 0 ..< list.high:
    for j in i + 1 .. list.high:
      if worths[j] > worths[i]:
        swap(list[i], list[j])
        swap(worths[i], worths[j])

func rankBySwapping*(worths: seq[Natural]): seq[int] =
  ## The same order for a long list, by a number that each item has: the places of those with the
  ## highest come first. It is quicker, as it knows when the highest that is left was found.
  if worths.len == 0: return @[]
  var items: seq[tuple[worth, place: int]]
  var left = newSeq[int](max(worths) + 1) ## how many items of each worth are not in order yet
  for place, worth in worths:
    items.add (int(worth), place)
    inc left[worth]
  var highest = left.high
  result = @[]
  for i in 0 .. items.high:
    while left[highest] == 0: dec highest
    var next = i
    while items[i].worth != highest:
      inc next
      if items[next].worth > items[i].worth: swap(items[i], items[next])
    dec left[highest]
    result.add items[i].place
