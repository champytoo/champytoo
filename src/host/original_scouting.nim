## What a team can learn of players and do about them, as long as the original knows and does it.

import std/options
import ../io/[layouts, records]
import ../mode/scouting
import ../sim/[games, search]
import computer, fraction_calls, guest_memory, layout, live_game, processor

type OriginalScouting = ref object of Scouting
  computer: Computer
  game: Game ## as it was read last
  values: seq[Option[float]] ## of the players, as far as they were asked for since then

const
  estimateWorth = 0x8B8D8'u32
  # A player of this club has none that is real. Chance is a part of what he is worth, each time.
  minorTeam = 0xA3AF40'u32.listed
  budgetOf = 0x7B678'u32
  checkAvailability = 0x80344'u32
  availableAnswers = [0'i8, 9]
  outOfReachAnswer = 1
  checkInterest = 0x80EB0'u32
  isInterested = 0
  askScout = 0x93144'u32
  advices = [none(Advice), some(recommended), some(highlyRecommended)]
  checkStanding = 0x7FFD0'u32
  bidStanding = 6
  outOfReachStanding = 1
  anything = -1
  randomNumber = 0x1E3C8'u32
  bestScout = 20
  whimCount = 256
  removeFromShortlist = 0x7FCB8'u32

  # The original keeps the last search as long as the program runs. The port's own form of it is in
  # the same place, so that a snapshot has it too. It begins with a number that tells it apart.
  lastSearch = 0x97F5A0'u32.listed
  lastSearchSize = 0xB4
  ownForm = 2'u8

proc newScouting*(computer: Computer; team: ClubId): Scouting =
  OriginalScouting(computer: computer, team: team)

func lowByte(answer: int32): int8 = cast[int8](answer and 0xFF)
  ## What a routine has returned that returns one byte.

method readGame(scouting: OriginalScouting): Game =
  scouting.game = scouting.computer.memory.readGame
  scouting.values = newSeq[Option[float]](scouting.game.players.len)
  scouting.game

method estimateValue(scouting: OriginalScouting; player: PlayerId): float =
  let known = scouting.values[int(player)]
  if known.isSome: return known.get
  result = scouting.computer.callForFraction(estimateWorth, {eax: int(player), edx: 1,
                                                             ebx: int(scouting.team)})
  let isPartlyChance = scouting.game.players[player].club ==
    some(ClubId(scouting.computer.memory.read(minorTeam, int16)))
  if not isPartlyChance: scouting.values[int(player)] = some(result)

proc clubOf(scouting: OriginalScouting; player: PlayerId): int =
  int(scouting.game.players[player].club.get)

proc askAvailability(scouting: OriginalScouting; player: PlayerId): int8 =
  scouting.computer.call(checkAvailability, {eax: scouting.clubOf(player), edx: int(player),
                                             ebx: int(scouting.team), ecx: 0}, 0, 0).lowByte

method isAvailable(scouting: OriginalScouting; player: PlayerId): bool =
  scouting.askAvailability(player) in availableAnswers

method wouldCome(scouting: OriginalScouting; player: PlayerId): bool =
  let isLoan = scouting.game.players[player].transferStatus == forLoan
  scouting.computer.call(checkInterest, {eax: int(player), edx: int(scouting.team), ebx: 0,
                                         ecx: ord(isLoan)}, 0, 0).lowByte == isInterested

method advise(scouting: OriginalScouting; scout: int; player: PlayerId): Option[Advice] =
  advices[scouting.computer.call(askScout, {eax: int(scouting.team), edx: scout,
                                            ebx: int(player)}).lowByte]

method findStanding(scouting: OriginalScouting; player: PlayerId): Standing =
  let isOutOfReach = scouting.askAvailability(player) == outOfReachAnswer
  let answer = scouting.computer.call(checkStanding, {
    eax: int(scouting.team), edx: int(player), ebx: anything,
    ecx: scouting.clubOf(player)}, 0).lowByte
  if isOutOfReach or answer == outOfReachStanding: outOfReach
  elif answer == bidStanding: hasBid
  else: ordinary

method countFunds(scouting: OriginalScouting): float =
  scouting.computer.callForFraction(budgetOf, {eax: int(scouting.team)})

method hireScout(scouting: OriginalScouting; scout: int) =
  ## He is as good as chance will have it.
  let computer = scouting.computer
  proc draw(range: int): int = int(computer.call(randomNumber, {eax: range}))
  var club = computer.memory.readClub(scouting.team)
  club.scouts[scout].skill = 1 + draw(bestScout)
  club.scouts[scout].whim = draw(whimCount)
  computer.memory.writeClub(scouting.team, club)

method takeOffShortlist(scouting: OriginalScouting; player: PlayerId) =
  scouting.computer.call(removeFromShortlist, {eax: int(scouting.team), edx: int(player), ebx: 0})

proc openLastSearch(memory: GuestMemory; isWriting: bool): Record =
  openRecord(memory.place(lastSearch, lastSearchSize), lastSearchSize, isWriting)

method recall(scouting: OriginalScouting): Option[Criteria] =
  let memory = scouting.computer.memory
  if memory.read(lastSearch, uint8) != ownForm: return none(Criteria)
  var criteria: Criteria
  memory.openLastSearch(isWriting = false).exchange(criteria)
  some(criteria)

method remember(scouting: OriginalScouting; criteria: Criteria) =
  let memory = scouting.computer.memory
  var kept = criteria
  memory.write(lastSearch, ownForm)
  memory.openLastSearch(isWriting = true).exchange(kept)
