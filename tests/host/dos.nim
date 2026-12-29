## The DOS services the program asks for with interrupt 21h.

import std/[options, os, strutils, tables, times]
import io/records
import original_saves/original_memory
import clock, computer, disk, input, mouse, processor

type DosError = enum
  notFound = 2, badHandle = 6, outOfMemory = 8, noMoreFiles = 18

const
  firstHandle = 5
  plainFile = 0
  screenDevice = 0x80D3
  dosExtender = 0x4734FFFF ## how DOS/4GW says that it is there

template cpu(computer: Computer): untyped = computer.processor

proc fail(computer: Computer; error: DosError) =
  ## Tell the program that its request failed, and why.
  computer.cpu.setFlag(carry, true)
  computer.cpu[ax] = uint32(error)

proc currentFile(computer: Computer): Option[DiskFile] =
  ## The open file that the program means.
  let handle = uint16(computer.cpu[bx])
  if handle in computer.openFiles: some(computer.openFiles[handle]) else: none(DiskFile)

proc currentName(computer: Computer): string =
  ## The name that the program gives.
  computer.memory.readText(computer.cpu[edx])

func freeHandle(computer: Computer): uint16 =
  ## The lowest handle that no open file has. The program's C library only knows small ones, and
  ## loses long writes to any other without a word.
  result = firstHandle
  while result in computer.openFiles: inc result

proc openFile(computer: Computer; mode: OpenMode) =
  let name = computer.currentName
  let file = computer.disk.open(name, mode)
  computer.log(mode, name, if file.isSome: "" else: "missing")
  if file.isNone: computer.fail(notFound)
  else:
    let handle = computer.freeHandle
    computer.openFiles[handle] = file.get
    computer.cpu[eax] = handle

proc closeFile(computer: Computer) =
  let file = computer.currentFile
  if file.isSome:
    file.get.close
    computer.openFiles.del uint16(computer.cpu[bx])

proc readFile(computer: Computer) =
  let file = computer.currentFile
  let data = if file.isSome: file.get.read(int(computer.cpu[ecx])) else: ""
  computer.memory.writeBytes(computer.cpu[edx], data)
  computer.cpu[eax] = uint32(data.len)

proc writeFile(computer: Computer) =
  ## Writing nothing at all means that the file ends here.
  let file = computer.currentFile
  let size = computer.cpu[ecx]
  let data = computer.memory.readBytes(computer.cpu[edx], int(size))
  if file.isNone or file.get.isConsole: computer.log("console:", data)
  elif size == 0: file.get.cut
  else: file.get.write(data)
  computer.cpu[eax] = size

proc moveInFile(computer: Computer) =
  let file = computer.currentFile
  if file.isNone:
    computer.fail(badHandle)
    return
  let distance = cast[int32]((computer.cpu[cx] shl 16) or computer.cpu[dx])
  let position = uint32(file.get.seek(distance, computer.cpu[al].meaning(FileOrigin)))
  computer.cpu[ax] = position and 0xFFFF
  computer.cpu[dx] = position shr 16

proc deleteFile(computer: Computer) =
  computer.log("delete", computer.currentName)
  if not computer.disk.delete(computer.currentName): computer.fail(notFound)

proc readAttributes(computer: Computer) =
  if computer.disk.findPath(computer.currentName).isSome: computer.cpu[cx] = 0x20
  else: computer.fail(notFound)

proc findFirst(computer: Computer) =
  ## Look for a file by its exact name.
  let path = computer.disk.findPath(computer.currentName)
  if path.isNone:
    computer.fail(noMoreFiles)
    return
  let answer = computer.searchResult + 0x15
  let name = path.get.extractFilename.toUpperAscii
  computer.memory.writeBytes(answer, "\x20\0\0\x21\x2A") # attributes, time and date
  computer.memory.write(answer + 5, uint32(getFileSize(path.get)))
  computer.memory.writeBytes(answer + 9, name[0 ..< min(name.len, 12)] & "\0")

proc readDate(computer: Computer) =
  let date = computer.clock.date
  computer.cpu[cx] = uint32(date.year)
  computer.cpu[dh] = uint32(ord(date.month))
  computer.cpu[dl] = uint32(date.monthday)
  computer.cpu[ax] = uint32((ord(date.weekday) + 1) mod 7) # DOS starts the week on Sunday

proc readTime(computer: Computer) =
  computer.look
  if computer.onTime != nil: computer.onTime(computer)
  let date = computer.clock.date
  computer.cpu[ch] = uint32(date.hour)
  computer.cpu[cl] = uint32(date.minute)
  computer.cpu[dh] = uint32(date.second)
  computer.cpu[dl] = uint32(date.nanosecond div 10_000_000)

proc readFreeSpace(computer: Computer) =
  ## Plenty of room on the disk.
  computer.cpu[ax] = 64
  computer.cpu[bx] = 0x7FFF
  computer.cpu[cx] = 512
  computer.cpu[dx] = 0xFFFF

proc allocateParagraphs(computer: Computer) =
  let address = computer.memory.allocate(computer.cpu[ebx] * 16)
  if address.isSome: computer.cpu[eax] = address.get else: computer.fail(outOfMemory)

proc checkKey(computer: Computer) =
  computer.ask
  computer.cpu[al] = if computer.input.nextKey.isSome: 0xFF else: 0
  computer.deliverMouse

proc readKey(computer: Computer) =
  let character = computer.input.takeCharacter
  if character.isSome: computer.cpu[al] = character.get
  else: computer.stop(failed, "the program waits for a key that nobody can press")

proc serveDos*(computer: Computer) =
  ## Answer interrupt 21h.
  computer.cpu.setFlag(carry, false)
  case computer.cpu[ah]
  of 0x07, 0x08: computer.readKey
  of 0x0B: computer.checkKey
  of 0x19: computer.cpu[ax] = 2 # the program is on drive C
  of 0x1A: computer.searchResult = computer.cpu[edx]
  of 0x2A: computer.readDate
  of 0x2C: computer.readTime
  of 0x30: computer.cpu[eax] = 7 # DOS 7
  of 0x35: computer.cpu[ebx] = 0 # no interrupt has a handler worth keeping
  of 0x36: computer.readFreeSpace
  of 0x3C: computer.openFile(creating)
  of 0x3D: computer.openFile(if (computer.cpu[al] and 3) == 0: OpenMode.reading else: changing)
  of 0x3E: computer.closeFile
  of 0x3F: computer.readFile
  of 0x40: computer.writeFile
  of 0x41: computer.deleteFile
  of 0x42: computer.moveInFile
  of 0x43: computer.readAttributes
  of 0x44: computer.cpu[dx] = if computer.currentFile.isSome: plainFile else: screenDevice
  of 0x47: computer.memory.write(computer.cpu[esi], 0'u8) # in the drive's top folder
  of 0x48: computer.allocateParagraphs
  of 0x4C: computer.stop(exited, $computer.cpu[al])
  of 0x4E: computer.findFirst
  of 0x4F: computer.fail(noMoreFiles) # there is never a second file of the same name
  of 0xFF: computer.cpu[eax] = dosExtender
  of 0x0E, 0x25, 0x3B, 0x49, 0x4A, 0x57, 0x58: discard # nothing has to be done for these
  else: computer.miss("DOS service " & computer.cpu[ax].toHex(4))
