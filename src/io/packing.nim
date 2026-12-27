## Data made shorter: what came before in the same way is only said to be there.
##
## Packed data are steps. Each has some new bytes, and then says how many follow that are the same
## as those so far back.

import counts

const
  leastSame = 6 ## bytes that are worth a step
  places = 1 shl 16 ## that are remembered of what came before
  farthest = 1 shl 20

func mark(data: string; at: int): int =
  ## A number for the next four bytes. Others may have the same one.
  const (factor, shift) = (0x9E3779B1'u32, 16)
  var bytes: uint32
  for i in 0 .. 3: bytes = bytes shl 8 or uint32(ord(data[at + i]))
  int(bytes * factor shr shift)

func countSame(data: string; one, other: int): int =
  ## How many bytes are the same from two places on.
  while other + result < data.len and data[one + result] == data[other + result]: inc result

func pack*(data: string): string =
  var latest = newSeq[int](places) ## where each mark was seen last, plus 1
  result.putCount data.len
  var (at, firstNew) = (0, 0)
  while at + leastSame <= data.len:
    let mark = data.mark(at)
    let before = latest[mark] - 1
    latest[mark] = at + 1
    let same = if before >= 0 and at - before <= farthest: data.countSame(before, at) else: 0
    if same < leastSame:
      inc at
      continue
    result.putCount at - firstNew
    result.add data[firstNew ..< at]
    result.putCount same
    result.putCount at - before
    at += same
    firstNew = at
  result.putCount data.len - firstNew
  result.add data[firstNew .. ^1]

func unpack*(data: string): string =
  ## The data as they were. Raises a `StoredError` if they were not packed so.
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
