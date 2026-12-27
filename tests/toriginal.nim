## The original has to start, open New Game and draw the right pictures.
##
## The checksums are of pictures that were looked at once. With the clock that moves only when
## looked at, a run is the same every time, random backgrounds included.

import std/unittest
import host/[computer, graphics_card, original, snapshot]
import player

func checksum(picture: Picture): uint32 =
  ## A number that changes when any pixel of the picture does.
  for pixel in picture: result = result * 65599 + pixel

proc pictureChecksum(player: Player): uint32 =
  let picture = new Picture
  player.original.computer.card.copyPicture(player.original.computer.memory, picture[])
  picture[].checksum

suite "the original":
  test "starts and opens New Game":
    let player = newPlayer()
    player.start
    check player.controlNumbers == [0, 4, 5, 6, 7, 99]
    check player.pictureChecksum == 3935125724'u32

    player.press(0)
    check player.controlNumbers == [0, 1, 2, 3, 4, 5, 6, 7, 8, 99]
    check player.pictureChecksum == 3587642019'u32

    player.press(0) # choose England
    check player.pictureChecksum == 854815778'u32

    player.press(doneControl)
    check player.controlNumbers == [1, 2, 3, 4, 5, 6, 7, 99]
    check player.pictureChecksum == 4293660035'u32
    player.original.close

  test "goes on from a snapshot as it would have without":
    let player = newPlayer()
    player.start
    player.press(0)
    let path = newFolder() & "/leagues"
    player.original.computer.saveSnapshot(player.original.program, path)
    let other = newPlayer()
    other.original.computer.restoreSnapshot(path)
    for someone in [player, other]:
      someone.press(0)
      someone.press(doneControl)
    check other.controlNumbers == [1, 2, 3, 4, 5, 6, 7, 99]
    check other.pictureChecksum == player.pictureChecksum
