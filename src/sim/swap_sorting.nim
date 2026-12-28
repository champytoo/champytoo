## Put a list in order the way the original does it.
##
## That decides which one of two equals comes first, and so what the player sees.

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
