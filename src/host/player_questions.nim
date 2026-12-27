## What the original still has to say about a player for the page of a team.
##
## The rules behind the answers belong to the simulation, and get to `sim/` when that does.

import std/options
import ../sim/[availability, games, matches, squads]
import computer, fraction_calls, guest_memory, layout, live_game, processor

const
  onCountryDuty = 0x67D98'u32
  checkCup = 0x67B28'u32
  cupBars = [none(Notice), some(cupTied), some(justMoved)]
  checkSuspension = 0x67A68'u32
  isSuspendedNow = 2
  listBids = 0x86B14'u32
  listSuitors = 0x7FEFC'u32
  findComplaint = 0x8143C'u32
  estimateWorth = 0x8B8D8'u32
  forAnyClub = -1
  loadHistory = 0x3C65C'u32 ## of a player, for the current slot
  noteSeason = 0x659AC'u32 ## keeps what he did so far this season
  countSeason = 0x65C80'u32 ## adds up what he did for one club
  everyCompetition = -1

func lowByte(answer: int32): int8 = cast[int8](answer and 0xFF)
  ## What a routine has returned that returns one byte.

proc saysAnything(computer: Computer; routine: Address; player: PlayerId): bool =
  ## Does a routine return a text about a player that is not empty?
  let text = cast[Address](computer.call(routine, {eax: int(player), edx: 0, ebx: 0}))
  computer.memory.read(text, uint8) != 0

proc readNews*(computer: Computer; team: ClubId; player: PlayerId;
               nextMatch: Option[Fixture]): PlayerNews =
  ## What is going on around a player of a team.
  let duty = computer.call(onCountryDuty, {eax: int(player), edx: 0, ebx: 0})
  result.isAwayWithCountry = duty.lowByte != 0
  if nextMatch.isSome:
    let competition = int(nextMatch.get.competition)
    let bar = computer.call(checkCup, {eax: int(player), edx: int(team), ebx: competition})
    result.cupBar = cupBars[bar.lowByte]
    let suspension = computer.call(checkSuspension, {eax: int(player), edx: competition})
    result.isSuspended = suspension.lowByte == isSuspendedNow
  result.hasBid = computer.saysAnything(listBids, player)
  result.isWanted = computer.saysAnything(listSuitors, player)

proc isUnhappy*(computer: Computer; player: PlayerId): bool =
  ## Does he complain about something?
  computer.call(findComplaint, {eax: int(player), edx: 0}).lowByte > 0

proc estimateValue(computer: Computer; player: PlayerId): float =
  ## What a player is worth, in pounds.
  computer.callForFraction(estimateWorth, {eax: int(player), edx: 1, ebx: forAnyClub})

proc readMember*(computer: Computer; game: Game; team: ClubId; id: PlayerId;
                 topic: SquadTopic): SquadMember =
  ## A player as a member of a team. While he is lent out, his season is that for the club where he
  ## plays now. So it is counted for this team, and then for the other one again.
  let memory = computer.memory
  proc count(club: Option[ClubId]) =
    computer.call(countSeason, {eax: int(id), edx: int(club.get), ebx: everyCompetition})
  let now = memory.readPlayer(id)
  let isLentOut = game.isLentOut(team, now)
  if isLentOut:
    computer.call(loadHistory, {eax: memory.readSlot, edx: int(id)})
    computer.call(noteSeason, {eax: int(id), edx: 0, ebx: 0}, 0, 0, 0, 0)
    count(now.club)
  result = SquadMember(id: id, player: memory.readPlayer(id))
  if topic == estimatedValue: result.value = computer.estimateValue(id)
  if isLentOut: count(now.loanClub)
