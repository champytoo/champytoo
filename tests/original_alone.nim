## What the original needs to be compared with a world while no part of the port helps it: it uses
## bytes that it has never set, and takes new luck from the clock.

import std/options
import forgotten, pairs
import host/[computer, live_grounds, live_random, processor, stand_ins]
import original_saves/[addresses, game_reader, original_memory]
import sim/[lists, random]
import sim/matches/grounds
from invented/invented_game import isInvented
from match_days import clearUnknowns
from player import computer, gameFolder

const
  (restartRandomAt, readClockAt) = (0x1E358'u32, 0x1E368'u32)
  (nameRoundAt, nextTextPlace) = (0x43FF4'u32, 0x1BE94'u32)
  chooseHostGroundsAt = 0x40410'u32

proc keepLuck(computer: Computer) =
  ## The original looks for names with a luck of their own, and then lets chance begin anew by the
  ## time of day. Let it go on instead with what it was before.
  let before = new Option[Random]
  let isByClock = new bool
  computer.onReaching(readClockAt, proc (computer: Computer) = isByClock[] = true)
  computer.onReaching(restartRandomAt, proc (computer: Computer) =
    if not isByClock[]:
      before[] = some(computer.memory.readRandom)
      return
    if before[].isSome: computer.memory.writeRandom(before[].get)
    before[] = none(Random)
    isByClock[] = false
    computer.returnFromRoutine)

proc leaveOutUnplannedRounds(computer: Computer) =
  ## Before the rounds of a competition are planned, their kind is a number without a name. For
  ## that the original shows the last name of another list.
  const (roundsAt, noRound, unnamed) = (0x676'u32, 0xFF'u8, 0'u8)
  let changed = new Option[Address]
  computer.onReaching(nameRoundAt, proc (computer: Computer) =
    let id = CompetitionId(computer.processor[eax] and 0xFF)
    let place = id.placeOf.address + roundsAt + (computer.processor[edx] and 0xFF) * 7
    if computer.memory.read(place, uint8) == noRound:
      computer.memory.write(place, unnamed)
      changed[] = some(place))
  computer.onReaching(nextTextPlace, proc (computer: Computer) =
    if changed[].isSome: computer.memory.write(changed[].get, noRound)
    changed[] = none(Address))

proc leaveOutFriendlyRounds(computer: Computer) =
  ## A friendly match has no round, and above its result the original writes what comes before its
  ## list of rounds: `Area Final, L2 Result`.
  const (kindIsReadAt, noRound) = (0x3D224'u32, 0xFF'u32)
  computer.onReaching(kindIsReadAt, proc (computer: Computer) =
    let kind = computer.processor[edx]
    if (kind and 0xFF) == noRound: computer.processor[edx] = kind and not 0xFF'u32)

proc chooseHostGrounds(computer: Computer) =
  ## Choose where a great competition of countries is played. The original ends the program if one
  ## of the clubs in France that it names for 1998 is missing.
  computer.standInFor(chooseHostGroundsAt, proc (computer: Computer; registers: Registers) =
    let memory = computer.memory
    memory.writeHostGrounds(memory.readGame.chooseHostGrounds(
      CompetitionId(registers[eax] and 0xFF))))

proc prepareOriginal*(pages: Pair) =
  ## Let the original go the same way as the port, wherever it goes by what it cannot know.
  if pages.isAlone: return
  let computer = pages.original.computer
  pages.clearUnknowns
  pages.setForgotten
  computer.keepLuck
  computer.leaveOutUnplannedRounds
  if gameFolder.isInvented: computer.chooseHostGrounds
  computer.leaveOutFriendlyRounds
