## Each fixed bug of the original: it is gone, and it is there when it is kept.

import std/unittest
import host/[computer, fixes, guest_memory, layout, original, processor]
import player, states

proc nameAfterMany(player: Player): string =
  ## Add names until there are more than the original can count with 16 bits and a sign, and look up
  ## the last one by its number.
  const addName = 0x1B704'u32
  const lookUpName = 0x1BA60'u32
  const nameCount = 0xA06068'u32
  const familyName = 2'u32
  const noOwner = 0xFFFFFFFF'u32
  const freeMemory = 0x30000'u32
  let found = new string
  player.perform(proc () =
    let computer = player.computer
    while (let number = computer.memory.read(nameCount.listed, uint32); number <= 0x8000):
      computer.memory.writeBytes(freeMemory, "Zz" & $number & "\0")
      computer.call(addName, {eax: freeMemory, edx: familyName, ebx: noOwner})
    # A text in the table comes after a byte of its own, which the routine leaves out.
    let text = cast[uint32](computer.call(lookUpName, {eax: 0x8000'u32}))
    if text in heapStart ..< memorySize: found[] = computer.memory.readText(text))
  found[]

suite "fixes":
  test "names past number 32767 are found":
    check restore(created).nameAfterMany == "Zz32768"
    check restore(created, OriginalOptions(keptBugs: {lostNames})).nameAfterMany != "Zz32768"
