## What a number in a file stands for.

import std/[options, typetraits]
import ../sim/named_values
import counts
export StoredError

func meaning*[T: enum](number: SomeInteger; values: typedesc[T]): T =
  ## The value with this number. Raises a `StoredError` if there is none.
  let value = T.numbered(int(number))
  if value.isNone:
    raise newException(StoredError, "there is no " & name(T) & " with the number " & $number)
  value.get
