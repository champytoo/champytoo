## What the app has to know about the game that is being played.

import std/[options, strutils]
import computer, guest_memory, layout, live_game

const
  humanManagers = 0xA4495A'u32.listed
  settingUpAt = 0xA44965'u32.listed
  savingDone = 0x45CEC'u32 ## in the routine that saves: every file is written

proc isPlaying*(computer: Computer): bool =
  ## Has a manager taken over a club, in a game that is ready? Before that there is little to lose,
  ## and nothing to go on from but the logos.
  computer.memory.read(humanManagers, uint8) > 0 and
    computer.memory.read(settingUpAt, uint8) == 0

func slotOf(fileName: string): Option[int] =
  ## The slot that a file like `pldata1.s16` belongs to, if it belongs to one.
  let name = fileName.toLowerAscii
  if name.len < 6 or not name.endsWith(".s16") or not name[^5].isDigit: return none(int)
  for letter in name[0 ..< ^5]:
    if not letter.isAlphaAscii: return none(int)
  some(parseInt($name[^5]))

proc belongsToGame*(computer: Computer; fileName: string): bool =
  ## Is this file part of the current game, and not of one in another slot?
  let number = slotOf(fileName)
  number.isNone or number.get == computer.memory.readSlot

func isPlayersSave*(fileName: string): bool =
  ## Is this the file that is only written when the player saves?
  fileName.toLowerAscii.startsWith("gndata") and slotOf(fileName).isSome

proc onSaved*(computer: Computer; action: Step) =
  ## Do `action` each time the player has saved the game.
  computer.onReaching(savingDone, action)
