## Little-endian numbers in a string of bytes, as DOS programs write them.

type Number* = SomeInteger | SomeFloat

func read*(data: string; offset: int; T: typedesc[Number]): T =
  ## The number of type `T` at `offset`.
  if offset < 0 or offset + sizeof(T) > data.len:
    raise newException(IndexDefect, "no number at offset " & $offset & " of " & $data.len)
  copyMem(addr result, addr data[offset], sizeof(T))
