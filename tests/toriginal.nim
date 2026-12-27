## The original has to start, open New Game and draw the right pictures.
##
## The checksums are of pictures that were looked at once. With the clock that moves only when
## looked at, a run is the same every time, random backgrounds included.

import host/[original, snapshot]
import pairs, player, suites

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
    check player.pictureChecksum == 2858457351'u32
    player.original.close

  test "goes on from a snapshot as it would have without":
    let player = newPlayer(originalOnly) # the port cannot go on in the middle of its own page
    player.start
    player.press(0)
    let path = newFolder() & "/leagues"
    player.computer.saveSnapshot(player.original.program, path)
    let other = newPlayer(originalOnly)
    other.computer.restoreSnapshot(path)
    for someone in [player, other]:
      someone.press(0)
      someone.press(doneControl)
    check other.controlNumbers == [1, 2, 3, 4, 5, 6, 7, 99]
    check other.pictureChecksum == player.pictureChecksum
