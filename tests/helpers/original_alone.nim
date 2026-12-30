## What the original needs to be compared with a world while no part of ChampyToo helps it.

import std/options
import pairs
import ../host/[addresses, computer, live_competitions, live_game, processor]
import original_saves/[game_reader, original_memory]
import sim/[lists, random]
import sim/matches/grounds
import sim/games except Player
from player import Player, computer, gameFolder
from ../invented/invented_game import isInvented
from match_days import clearUnknowns

# --- Forgotten ---
# Bytes that the original uses without having set them. There is then whatever was left on the
# stack, which ChampyToo cannot know. So that both can be compared, let there be what mostly is.

const
  levelBegun = 0x8A9A9'u32 ## where it works out how good a player is for a buyer
  # How much better somebody gets between 27 and 30, from `esp`.
  growthAt = 0x1C'u32
  # How much luck the first candidate for a team without a manager has, from `esp`.
  choiceBegun = 0x50E6B'u32
  luckAt = 0x14'u32
  # Where it finds that a team has too few players, and where it works out how good both teams are
  # for the result that it makes up then. It leaves that out, although it has the lines for it, and
  # takes what is on the stack.
  tooFewFound = [0x53C27'u32, 0x53C61]
  comparisonBegins = 0x53F04'u32
  frameSize = 0x110 + 6 * 4 ## with the registers that it saves
  places = [0x76, 0x92, 0xD8, 0xE4]
  usualAtStart = [0'i8, 60, 0, 0] ## when a game is created
  usualLater = [-81'i8, -81, 0, 0]

proc setLevelGrowth(computer: Computer) =
  computer.memory.write(computer.processor[esp] + growthAt, 0'u8)

proc setFirstLuck(computer: Computer) =
  computer.memory.write(computer.processor[esp] + luckAt, 0'u16)

proc setCompletion(computer: Computer) =
  let memory = computer.memory
  let usual = if memory.read(settingUpAt, uint8) != 0: usualAtStart else: usualLater
  for i, place in places:
    memory.write(computer.processor[esp] - uint32(frameSize - place), usual[i])

proc compareTeams(computer: Computer) =
  let isNamed = (computer.processor[eax] and 0xFF) != 0
  if not isNamed: computer.processor[eip] = comparisonBegins.listed

proc setForgotten*(ours: Player) =
  ## From now on. ChampyToo needs less of it, as it has its own way to make up what is not known.
  ours.computer.onReaching(levelBegun, setLevelGrowth)

proc setForgottenOfOriginal*(original: Player) =
  ## The same for the original alone, which needs more of it.
  original.setForgotten
  original.computer.onReaching(choiceBegun, setFirstLuck)
  original.computer.onReaching(completeAt, setCompletion) # ChampyToo does this itself
  for place in tooFewFound: original.computer.onReaching(place, compareTeams)

proc setForgotten*(pair: Pair) =
  ## In both.
  pair.ours.setForgotten
  if not pair.isAlone: pair.original.setForgottenOfOriginal

# --- Unused luck ---
# Random numbers that the original draws for nothing.

proc wasteNoLuck*(computer: Computer) =
  ## The original draws a number that it does not use whenever a team is to be chosen.
  let isChoosing = new bool
  computer.onReaching(chooseTeamAt, proc (computer: Computer) = isChoosing[] = true)
  computer.onReaching(drawNumberAt, proc (computer: Computer) =
    if isChoosing[]: computer.returnFromRoutine
    isChoosing[] = false)

# --- Spare record ---
# The record behind the last player of the original.

proc clearSpareRecord*(memory: OriginalMemory) =
  ## The original takes the skills of a new manager from the record behind the last player. What is
  ## left there from earlier is not in a world.
  let (place, size) = PlayerId(memory.countPlayers).placeOf
  zeroMem(memory.place(place, size), size)

template withClearSpareRecord*(memory: OriginalMemory; isWanted: bool; action: untyped) =
  ## Do something while that record is empty. Afterwards what was there is back, as it can be a
  ## player who was made up for a match.
  let (place, size) = PlayerId(memory.countPlayers).placeOf
  let before = memory.readBytes(place, size)
  if isWanted: memory.clearSpareRecord
  action
  if isWanted: memory.writeBytes(place, before)

# --- Original alone ---
# What the original needs to be compared with a world while no part of ChampyToo helps it: it uses
# bytes that it has never set, and takes new luck from the clock.

const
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
  ## Let the original go the same way as ChampyToo, wherever it goes by what it cannot know.
  if pages.isAlone: return
  let computer = pages.original.computer
  pages.clearUnknowns
  pages.setForgotten
  computer.keepLuck
  computer.leaveOutUnplannedRounds
  if gameFolder.isInvented: computer.chooseHostGrounds
  computer.leaveOutFriendlyRounds
