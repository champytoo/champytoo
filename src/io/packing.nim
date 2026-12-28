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
