## Data made shorter, with the zippy library.

import zippy
import counts

func pack*(data: string): string =
  {.cast(noSideEffect).}: # it draws a random number, but only for another format than this
    compress(data, BestSpeed, dfZlib)

func unpack*(data: string): string =
  ## The data as they were. Raises a `StoredError` if they were not packed so.
  try:
    {.cast(noSideEffect).}: uncompress(data, dfZlib)
  except ZippyError as error: raise newException(StoredError, error.msg)

func unpackSteps*(data: string): string =
  ## Data from before the library was used, as they were. They are steps: each has some new bytes,
  ## and then says how many follow that are the same as those so far back.
  var cursor = Cursor(data: data)
  let size = cursor.takeCount
  while true:
    result.add cursor.takeBytes(cursor.takeCount)
    if result.len >= size: break
    let (same, back) = (cursor.takeCount, cursor.takeCount)
    if back notin 1 .. result.len or same > size - result.len:
      raise newException(StoredError, "the packed data make no sense")
    for _ in 1 .. same: result.add result[^back]
  if result.len != size: raise newException(StoredError, "the packed data have another size")
