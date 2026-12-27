## What the original still has to say about a player for the page of a team.
##
## The rules behind the answers belong to the simulation, and get to `sim/` when that does.

import std/options
import ../io/texts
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
  complaintAt = 0x8BF5B0'u32.listed ## its words
  estimateWorth = 0x8B8D8'u32
  forAnyClub = -1
  loadHistory = 0x3C65C'u32 ## of a player, for the current slot
  noteSeason = 0x659AC'u32 ## keeps what he did so far this season
  countSeason = 0x65C80'u32 ## adds up what he did for one club
  everyCompetition = -1

func lowByte*(answer: int32): int8 = cast[int8](answer and 0xFF)
  ## What a routine has returned that returns one byte.

proc askForText(computer: Computer; routine: Address; player: PlayerId): string =
  ## What a routine says about a player.
  let text = cast[Address](computer.call(routine, {eax: int(player), edx: 0, ebx: 0}))
  computer.memory.readText(text).decode

proc isAwayWithCountry*(computer: Computer; player: PlayerId): bool =
  ## Is he with his national team now?
  computer.call(onCountryDuty, {eax: int(player), edx: 0, ebx: 0}).lowByte != 0

proc findCupBar*(computer: Computer; team: ClubId; player: PlayerId;
                 competition: CompetitionId): Option[Notice] =
  ## Why a player of a team is not allowed in a competition.
  let bar = computer.call(checkCup, {eax: int(player), edx: int(team), ebx: int(competition)})
  cupBars[bar.lowByte]

proc readNews*(computer: Computer; team: ClubId; player: PlayerId;
               nextMatch: Option[Fixture]): PlayerNews =
  ## What is going on around a player of a team.
  result.isAwayWithCountry = computer.isAwayWithCountry(player)
  if nextMatch.isSome:
    let competition = int(nextMatch.get.competition)
    result.cupBar = computer.findCupBar(team, player, nextMatch.get.competition)
    let suspension = computer.call(checkSuspension, {eax: int(player), edx: competition})
    result.isSuspended = suspension.lowByte == isSuspendedNow
  result.hasBid = computer.askForText(listBids, player) != ""
  result.isWanted = computer.askForText(listSuitors, player) != ""

proc isUnhappy*(computer: Computer; player: PlayerId): bool =
  ## Does he complain about something?
  computer.call(findComplaint, {eax: int(player), edx: 0}).lowByte > 0

proc estimateValue(computer: Computer; player: PlayerId): float =
  ## What a player is worth, in pounds.
  computer.callForFraction(estimateWorth, {eax: int(player), edx: 1, ebx: forAnyClub})

proc readTransferNews*(computer: Computer; player: PlayerId): TransferNews =
  ## Who wants a player, and whether he wants to stay.
  result.value = computer.estimateValue(player)
  result.bidders = computer.askForText(listBids, player)
  result.suitors = computer.askForText(listSuitors, player)
  if computer.isUnhappy(player):
    result.complaint = computer.memory.readText(complaintAt).decode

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
