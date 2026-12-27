## The names of the slots, in the file where the original keeps them all.

import std/strutils

const slotNameSize* = 0x50

func slotNameIn*(index: string; slot: int): string =
  ## The name of a slot, or none if the file is too short for it.
  let start = (slot - 1) * slotNameSize
  if index.len < start + slotNameSize: return
  let name = index[start ..< start + slotNameSize]
  name[0 ..< max(0, name.find('\0'))]
