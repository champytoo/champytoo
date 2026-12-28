## Finding the players that the file of past seasons names, by name.
##
## For each of the file's 19,596 people the original goes through all players of the game, up to
## twice, and compares names last. The shortcut lets it look only at those with the same name; it
## still decides itself which of them is meant.

import std/tables
import original_saves/[addresses, original_memory]
import capitals, computer, processor

const
  loadHistory = 0x3C10C'u32 ## the routine that reads the file
  nextPlayer = 0x3C4F6'u32 ## in its search: is there another player to look at?
  currentPlayerAt = 0x14C'u32 ## from `esp`; the wanted name is at `esp` itself
  playerCount = 0xA3AF32'u32.listed
  players = 0x1F3DE0'u32.listed
  playerSize = 360'u32

type PlayersByName = Table[string, seq[int16]] ## their numbers, in order

func readPlayerName(memory: OriginalMemory; number: int16): string =
  ## A player's whole name in capitals, put together as the original does: `SHEARER,ALAN`.
  let player = players + uint32(number) * playerSize
  let firstName = memory.readText(memory.read(player, Address)).toCapitals
  let familyName = memory.readText(memory.read(player + 4, Address)).toCapitals
  familyName & (if firstName.len > 0: "," else: "") & firstName

func indexPlayers(memory: OriginalMemory): PlayersByName =
  result = initTable[string, seq[int16]]()
  for number in 0'i16 ..< memory.read(playerCount, int16):
    result.mgetOrPut(memory.readPlayerName(number), @[]).add number

proc skipOthers(computer: Computer; playersByName: PlayersByName) =
  ## Make the current player the next one with the wanted name, or go past the last player.
  let stack = computer.processor[esp]
  let current = computer.memory.read(stack + currentPlayerAt, int16)
  let wanted = computer.memory.readText(stack).toCapitals
  var next = computer.memory.read(playerCount, int16)
  for number in playersByName.getOrDefault(wanted):
    if number >= current:
      next = number
      break
  computer.memory.write(stack + currentPlayerAt, next)

proc takeHistoryShortcuts*(computer: Computer) =
  var playersByName: PlayersByName # shared by the two steps
  computer.onReaching(loadHistory, proc (computer: Computer) = playersByName.clear)
  computer.onReaching(nextPlayer, proc (computer: Computer) =
    if playersByName.len == 0: playersByName = computer.memory.indexPlayers
    computer.skipOthers(playersByName))
