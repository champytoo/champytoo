## Save, quit, start again and restore: the game has to be the one that was saved.
##
## The restored game is saved again, and that has to give the same files. It takes two rounds: the
## original saves the first two of a club's seven names in the wrong order, so that each restoring
## swaps them. Nothing reads those two.

import std/[strutils, tables, unittest]
import host/[computer, disk, layout]
import io/bytes
import player, states

const
  saveControl = 0
  yesControl = 1
  restoreControl = 4
  optionsControl = 6
  mainMenuControls = [0, 1, 2, 3, 4, 5, 6]
  namesFile = "nmdata1.s16"

type Files = OrderedTable[string, string]

proc save(player: Player): Files =
  ## Save from the main menu, and return all files. The game then asks whether to quit.
  player.press(optionsControl)
  player.press(saveControl)
  for name in player.computer.disk.writtenFiles:
    result[name] = player.computer.disk.readWritten(name)

proc startAgain(player: Player): Player =
  ## Quit, start the program again and restore what was saved.
  player.press(yesControl)
  check player.pressLast(doneControl).reason == exited # the page that thanks the player
  result = newPlayer(writtenFolder = player.computer.disk.writtenFolder)
  result.start
  result.press(restoreControl)
  check result.controlNumbers == mainMenuControls

func isAddress(text: string; at: int): bool =
  ## Do the four bytes from `at` hold the address of something the game allocated?
  at >= 0 and at + 4 <= text.len and text.read(at, uint32) in heapStart ..< heapStart + 0x1000000

func withoutUseCounts(names: string): string =
  ## The saved table of names without the use counts of the commentary's texts, which are counted
  ## once more with each restoring. Each name is its length, its text and a record of 13 bytes.
  const textKind = 5
  result = names
  var at = 4 # after the number of names
  for _ in 1 .. names.read(0, uint32):
    let record = at + 2 + names.read(at, uint16).int
    if names.read(record + 4, uint8) == textKind: result[record + 11 .. record + 12] = "--"
    at = record + 13

func firstDifference(saved, again: string): int =
  ## Where the contents of a file differ, or -1. The original saves addresses too, and those change.
  if saved.len != again.len: return min(saved.len, again.len)
  for at in 0 ..< saved.len:
    if saved[at] == again[at]: continue
    var isInAddress = false
    for start in at - 3 .. at:
      if saved.isAddress(start) and again.isAddress(start): isInAddress = true
    if not isInAddress: return at
  -1

func prepare(name, contents: string): string =
  ## A saved file without what the original is known to change. It looks names up without regard to
  ## capitals, so of two players whose names only differ in them, one gets the other's.
  if name == namesFile: contents.withoutUseCounts else: contents.replace("de Souza", "De Souza")

proc differences(saved, again: Files): seq[string] =
  for name, contents in saved:
    let at = firstDifference(prepare(name, contents), prepare(name, again[name]))
    if at >= 0: result.add name & " at " & at.toHex(6)

suite "saving":
  test "a restored game is the one that was saved":
    var player = restore(mainMenu)
    let saved = player.save
    var again: Files
    for _ in 1 .. 2:
      player = player.startAgain
      again = player.save
    check differences(saved, again) == newSeq[string]()
