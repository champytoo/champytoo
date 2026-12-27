## How the port makes up what is not known of a player, against the original's way.

import std/[os, random, strutils, unittest]
import host/[computer, guest_memory, layout, live_game, processor]
import pairs, states

const
  complete = 0x49138'u32
  playersAt = 0x1F3DE0'u32.listed
  playerSize = 0x168
  randomAt = 0xF6ED8'u32.listed
  settingUpAt = 0xA44965'u32.listed
  attributesAt = 0xEA'u32
  attributeCount = 24
  frameSize = 0x110 + 7 * 4 ## of the original's routine, with what it saves
  # Bytes of it that are used without being set. This is what they mostly are when a game is
  # created, and at the end of a season.
  forgottenPlaces = [0x76, 0x92, 0xD8, 0xE4]
  forgottenAtStart = [0'i8, 60, 0, 0]
  forgottenLater = [-81'i8, -81, 0, 0]
  seasonState = seasonFolder / "1998-06"

proc forget(memory: GuestMemory; start: Address; random: var Rand) =
  ## Leave a player with less than everything known.
  proc blank(offset, size: int) =
    for i in 0 ..< size: memory.write(start + uint32(offset + i), 0'u8)
  for (offset, size) in [(0x14, 1), (0x15, 1), (0x16, 1), (0x17, 2), (0x18, 2), (0x1A, 2),
                         (0x1C, 2)]:
    if random.rand(2) == 0: blank(offset, size)
  if random.rand(3) == 0: # somebody who can play in some places, but has none of his own
    for offset in [0x17'u32, 0x18, 0x19]:
      memory.write(start + offset, uint8(random.rand(255)) and 0x55)
  if random.rand(9) == 0: memory.write(start + 0x1C, -1'i16)
  let mostUnknown = random.rand(attributeCount)
  for i in 0 ..< attributeCount:
    if random.rand(attributeCount) < mostUnknown: blank(int(attributesAt) + i, 1)
    elif random.rand(3) == 0:
      memory.write(start + attributesAt + uint32(i), uint8(random.rand(1 .. 7)))

proc completeAll(computer: Computer; isNewGame: bool; step: int): seq[Note] =
  let memory = computer.memory
  var random = initRand(5)
  memory.write(settingUpAt, uint8(isNewGame))
  for number in countup(0, memory.countPlayers - 1, step):
    let start = playersAt + uint32(number * playerSize)
    if random.rand(4) > 0: memory.forget(start, random)
    let before = memory.readBytes(start, playerSize)
    for i, place in forgottenPlaces:
      memory.write(computer.processor[esp] - uint32(frameSize - place),
                   if isNewGame: forgottenAtStart[i] else: forgottenLater[i])
    computer.call(complete, {eax: number, edx: 0})
    result.add Note(what: "player " & $number & " " & before.toHex,
                    result: memory.readBytes(start, playerSize) & memory.readBytes(randomAt, 4))

proc completeAtStart(computer: Computer): seq[Note] = computer.completeAll(true, 3)
proc completeLater(computer: Computer): seq[Note] = computer.completeAll(false, 3)

suite "what is not known of a player":
  test "is made up as in the original when a game begins":
    let pair = newPair(mainMenu)
    pair.doBoth(completeAtStart)
    pair.compareEverything
  test "is made up as in the original for those who come later":
    let pair = newPair(if fileExists(seasonState): seasonState else: mainMenu.makePath)
    pair.doBoth(completeLater)
    pair.compareEverything
