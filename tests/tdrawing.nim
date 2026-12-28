## Draw again what the original says it draws, and compare every pixel.

import std/[sequtils, tables]
import original_saves/[addresses, original_memory]
import host/[computer, drawing, graphics_card, processor]
import canvas, following, player, states, suites

const
  pageAt = 0xA47702'u32.listed
  writeText = 0x1A68C'u32
  penX = 0xADFE62'u32.listed
  penY = 0xADFE64'u32.listed
  fontAt = 0xF41E4'u32.listed
  leastRoomAt = 0xADFE52'u32.listed
  keepPage = 0x1B0F4'u32
  putOnPage = 0x1B180'u32
  blockHead = 6 ## width, height and depth, before the pixels
  spareMemory = 0x4F00000'u32 ## far into the heap, where the original has nothing
  pitchPage = [79, 83] ## the way to it from the choice of a team
  steps = 80

proc findDifference(copy, original: Picture): string =
  ## The first pixel that differs, or "".
  for i, color in original:
    if copy[i] != color:
      return $(i mod pictureWidth) & "," & $(i div pictureWidth) & " is " & $copy[i] & ", not " &
             $color
  ""

proc compare(follower: Follower; where: string) =
  ## The page and the screen have to be the same as the original's.
  let computer = follower.player.computer
  let original = new Picture
  checkpoint(where)
  computer.card.copyPicture(computer.memory, original[])
  require findDifference(follower.canvas.pictures[shownScreen][], original[]) == ""
  copyMem(addr original[], computer.memory.place(pageAt, sizeof(Picture)), sizeof(Picture))
  require findDifference(follower.canvas.pictures[hiddenPage][], original[]) == ""

proc press(follower: Follower; number: int) =
  follower.player.press(number)
  follower.compare("after control " & $number)

proc wander(state: State): PlainCanvas =
  ## Press all kinds of controls, one after another.
  let follower = follow(state)
  for step in 1 .. steps:
    let number = follower.wander
    follower.compare("step " & $step & ", control " & $number)
  follower.canvas

proc writeSpaced(): PlainCanvas =
  ## Call the routine for text as the page of team form does. At the start of a season that page is
  ## still empty.
  let follower = follow(mainMenu)
  let computer = follower.player.computer
  computer.memory.writeBytes(spareMemory, "WDLil\0")
  for (address, value) in [(penX, 100'i16), (penY, 200), (fontAt, 3), (leastRoomAt, 11)]:
    computer.memory.write(address, value)
  follower.player.perform(proc () = computer.call(writeText, {eax: int(spareMemory)}))
  follower.compare("spaced text")
  follower.canvas

proc putChanged(): PlainCanvas =
  ## Keep a part of the page, change it where it is kept, and put it elsewhere.
  let follower = follow(mainMenu)
  let computer = follower.player.computer
  proc call(routine: Address; registers: array[4, (Register, int)]) =
    follower.player.perform(proc () = computer.call(routine, registers, int(spareMemory)))
    follower.compare("a kept part")
  call(keepPage, {eax: 10, edx: 20, ebx: 49, ecx: 39})
  call(putOnPage, {eax: 100, edx: 120, ebx: int(spareMemory), ecx: 3})
  computer.memory.write(spareMemory + blockHead, 129'u8)
  call(putOnPage, {eax: 200, edx: 220, ebx: int(spareMemory), ecx: 3})
  follower.canvas

suite "what the original draws":
  var counts: CountTable[string]

  test "is the same when drawn again, from the main menu":
    counts.merge(wander(mainMenu).counts)

  test "is the same from the choice of a team":
    counts.merge(wander(matchDay).counts)

  test "is the same with the picture of the pitch, which does not fill the screen":
    let follower = follow(matchDay)
    for number in pitchPage: follower.press(number)
    counts.merge(follower.canvas.counts)

  test "is the same for a text whose letters all have the same room":
    counts.merge(writeSpaced().counts)

  test "is the same when the original changes what it has kept":
    let commands = putChanged().counts
    check commands["putBackCommand hiddenPage"] == 1
    check commands["pictureCommand 40x20"] == 1

  test "is told without pixels where the screen looks as before":
    let follower = follow(mainMenu)
    follower.wander
    follower.commands.setLen(0)
    for _ in 1 .. steps div 2: follower.wander
    check not follower.commands.anyIt(it.kind == pictureCommand and it.canvas == shownScreen)

  test "was of every kind":
    for kind in ["fillCommand", "shadeCommand", "lineCommand", "lineCommand with gaps",
                 "textCommand", "textCommand with room", "keepCommand hiddenPage",
                 "keepCommand shownScreen", "putBackCommand hiddenPage",
                 "putBackCommand shownScreen", "pictureCommand 303x429"]:
      checkpoint(kind)
      check kind in counts
