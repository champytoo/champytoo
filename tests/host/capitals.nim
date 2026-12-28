## The original's way of writing a text in capitals, which it compares names by.

import original_saves/[addresses, original_memory]

func toCapital*(letter: char): char =
  ## The capital of a to z and of the accented letters E0 to FD; any other character as it is.
  if letter in {'a' .. 'z', '\xE0' .. '\xFD'}: char(ord(letter) - 0x20) else: letter

func toCapitals*(text: string): string =
  result = ""
  for letter in text: result.add letter.toCapital

func compareInCapitals*(memory: OriginalMemory; wanted: string; address: Address;
                        whole = true): int =
  ## Whether `wanted`, in capitals, comes before the text at `address` (negative), after it
  ## (positive), or is the same. Without `whole` it is enough that the text begins with it.
  var next = address
  for letter in wanted:
    let other = char(memory.read(next, uint8)).toCapital
    if letter != other: return cmp(letter, other)
    inc next
  if whole and memory.read(next, uint8) != 0: -1 else: 0
