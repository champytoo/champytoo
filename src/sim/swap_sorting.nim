## Put a list in order the way the original does it.
##
## That decides which one of two equals comes first, and so what the player sees.

func sortBySwapping*[T](list: var openArray[T];
                        isBefore: proc (one, other: T): bool {.noSideEffect.}) =
  ## `isBefore` tells whether one has to come before another.
  for i in 0 ..< list.high:
    for j in i + 1 .. list.high:
      if isBefore(list[j], list[i]): swap(list[i], list[j])
