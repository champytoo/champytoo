## What the original writes with its own C library has to end up in the file.

import std/[options, strutils]
import original_saves/[addresses, original_memory]
import host/[computer, disk, processor]
import player, suites

const
  openFile = 0xBDAE8'u32 ## the library's `fopen`, `fclose` and `fwrite`
  closeFile = 0xBE7DE'u32
  writeFile = 0xBF258'u32
  nameAt = 0x30000'u32
  modeAt = 0x30100'u32
  recordAt = 0x40000'u32
  openCount = 40 ## more than the library has room for at a time
  recordCount = 3
  recordSizes = [1, 511, 512, 4096, 5000, 43500]

proc call(player: Player; routine: Address; registers: seq[(Register, int)]): int =
  ## Call one of the library's routines.
  let answer = new int
  player.perform(proc () = answer[] = player.computer.call(routine, registers))
  answer[]

proc open(player: Player; name, mode: string): int =
  ## Open a file the way the original does.
  player.computer.memory.writeBytes(nameAt, name & "\0")
  player.computer.memory.writeBytes(modeAt, mode & "\0")
  result = player.call(openFile, @{eax: int(nameAt), edx: int(modeAt)})
  doAssert result != 0, "cannot open " & name

proc close(player: Player; stream: int) = discard player.call(closeFile, @{eax: stream})

proc write(player: Player; stream: int; data: string) =
  player.computer.memory.writeBytes(recordAt, data)
  discard player.call(writeFile, @{eax: int(recordAt), edx: data.len, ebx: 1, ecx: stream})

suite "the original's files":
  let somebody = newPlayer()
  somebody.start
  let disk = somebody.computer.disk

  test "can be opened again and again":
    for _ in 1 .. openCount: somebody.close(somebody.open("players.db1", "rb"))

  test "hold records of any size":
    for size in recordSizes:
      let name = "test" & $size & ".s16"
      let record = "Goal! ".repeat(size div 6 + 1)[0 ..< size]
      disk.replaceWritten(name, "?".repeat(size * (recordCount + 1))) # an older, longer file
      let stream = somebody.open(name, "wb")
      for _ in 1 .. recordCount: somebody.write(stream, record)
      somebody.close(stream)
      checkpoint(name)
      let isWhole = disk.readWritten(name) == record.repeat(recordCount)
      check isWhole

  test "are not made for the null device and the console":
    for name in ["nul", "CON"]:
      let stream = somebody.open(name, "wb")
      somebody.write(stream, "Goal!")
      somebody.close(stream)
      check disk.findPath(name).isNone
