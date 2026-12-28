## Lists whose items go by a number of their own kind, so that nobody looks up a club by the number
## of a player.

import std/hashes

const
  mostCompetitions* = 100 ## that the books of clubs and players have places for
  mostInOriginal* = 50 ## the same in the files and the memory of the original

type
  ClubId* = distinct int16
  PlayerId* = distinct int16
  ManagerId* = distinct int16
  HumanId* = distinct int16
  CompetitionId* = distinct int16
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

iterator ids*[Id, T](list: List[Id, T]): Id =
  ## The number of each item, in order.
  for i in 0 ..< list.items.len: yield Id(i)

iterator pairs*[Id, T](list: List[Id, T]): (Id, lent T) =
  for i in 0 ..< list.items.len: yield (Id(i), list.items[i])
