## What the original still has to say about a player for the page of a team.
##
## The rules behind the answers belong to the simulation, and get to `sim/` when that does.

import std/options
import ../io/texts
import ../sim/[availability, bans, complaints, games, market, matches, random, squads, worth]
import ../ui/report_texts
import careers_bridge, computer, guest_memory, layout, live_game, live_market, live_permits,
    live_random, processor

const
  listBids = 0x86B14'u32
  listSuitors = 0x7FEFC'u32
  countSeason = 0x65C80'u32 ## adds up what he did for one club
  everyCompetition = -1

func lowByte*(answer: int32): int8 = cast[int8](answer and 0xFF)
  ## What a routine has returned that returns one byte.

proc askForText(computer: Computer; routine: Address; player: PlayerId): string =
  ## What a routine says about a player.
  let text = cast[Address](computer.call(routine, {eax: int(player), edx: 0, ebx: 0}))
  computer.memory.readText(text).decode

proc readNews*(computer: Computer; team: ClubId; player: PlayerId;
               nextMatch: Option[Fixture]): PlayerNews =
  ## What is going on around a player of a team.
  let permits = computer.memory.newPermits
  result.isAwayWithCountry = permits.isAwayWithCountry(player)
  if nextMatch.isSome:
    let competition = nextMatch.get.competition
    result.cupBar = permits.findCupBar(player, team, competition)
    result.isSuspended = permits.findBan(player, some(competition)) == bannedNow
  result.hasBid = computer.askForText(listBids, player) != ""
  result.isWanted = computer.askForText(listSuitors, player) != ""

proc askForComplaint(live: LiveMarket; player: PlayerId): Option[Complaint] =
  ## What he complains about. The question can make him unhappier. Those who are made up never do.
  if int(player) >= live.computer.memory.countPlayers: return none(Complaint)
  var complaint: Option[Complaint]
  live.lookAgain
  live.change(proc (market: var Market; random: var Random) =
    complaint = market.findComplaint(player, random))
  complaint

proc isUnhappy*(live: LiveMarket; player: PlayerId): bool =
  ## Does he complain about something?
  live.askForComplaint(player).isSome

proc estimateValue(live: LiveMarket; player: PlayerId): float =
  ## What a player is worth, in pounds.
  let memory = live.computer.memory
  live.lookAgain
  live.open
  var random = memory.readRandom
  if int(player) < memory.countPlayers:
    result = live.market.estimateWorth(player, asked, none(ClubId), random)
  else: # he is made up, and not on the market
    var market = live.market
    memory.addMadeUpPlayer(market.game, player)
    result = market.estimateWorth(player, asked, none(ClubId), random)
  memory.writeRandom(random)

proc readTransferNews*(live: LiveMarket; player: PlayerId): TransferNews =
  ## Who wants a player, and whether he wants to stay.
  let computer = live.computer
  result.value = live.estimateValue(player)
  result.bidders = computer.askForText(listBids, player)
  result.suitors = computer.askForText(listSuitors, player)
  let complaint = live.askForComplaint(player)
  if complaint.isSome:
    result.complaint = live.market.player(player).summarizeComplaint(complaint.get)

proc readMember*(live: LiveMarket; game: Game; team: ClubId; id: PlayerId;
                 topic: SquadTopic): SquadMember =
  ## A player as a member of a team. While he is lent out, his season is that for the club where he
  ## plays now. So it is counted for this team, and then for the other one again.
  let (computer, memory) = (live.computer, live.computer.memory)
  proc count(club: Option[ClubId]) =
    computer.call(countSeason, {eax: int(id), edx: int(club.get), ebx: everyCompetition})
  let now = memory.readPlayer(id)
  let isLentOut = game.isLentOut(team, now)
  if isLentOut:
    computer.openCareer(id)
    count(now.club)
  result = SquadMember(id: id, player: memory.readPlayer(id))
  if topic == estimatedValue: result.value = live.estimateValue(id)
  if isLentOut: count(now.loanClub)
