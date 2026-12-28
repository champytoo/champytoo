## What the page of a team has to know about a player, from the original's memory.

import std/[options, sequtils, strutils]
import sim/[availability, bans, complaints, games, market, matches, random,
    shortlists, squads, worth]
import ui/report_texts
import careers_bridge, computer, live_game, live_market, live_permits, live_random

proc readNews*(live: LiveMarket; team: ClubId; player: PlayerId;
               nextMatch: Option[Fixture]): PlayerNews =
  ## What is going on around a player of a team.
  let permits = live.computer.memory.newPermits
  result.isAwayWithCountry = permits.isAwayWithCountry(player)
  if nextMatch.isSome:
    let competition = nextMatch.get.competition
    result.cupBar = permits.findCupBar(player, team, competition)
    result.isSuspended = permits.findBan(player, some(competition)) == bannedNow
  live.lookAgain
  live.open
  result.hasBid = live.market.deals.listBidders(player).len > 0
  result.isWanted = live.market.game.listSuitors(player).len > 0

proc askForComplaint(live: LiveMarket; player: PlayerId; withQuiet = false): Option[Complaint] =
  ## What he complains about, or also what he does not say. The question can make him unhappier.
  ## Those who are made up never complain.
  if int(player) >= live.computer.memory.countPlayers: return none(Complaint)
  var complaint: Option[Complaint]
  live.lookAgain
  live.change(proc (market: var Market; random: var Random) =
    complaint = if withQuiet: market.findGrief(player, random)
                else: market.findComplaint(player, random))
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

func nameAll(game: Game; clubs: seq[ClubId]): string =
  clubs.mapIt(game.clubs[it].englishShortName).join("/")

proc readTransferNews*(live: LiveMarket; player: PlayerId): TransferNews =
  ## Who wants a player, and whether he wants to stay.
  result.value = live.estimateValue(player)
  let game {.cursor.} = live.market.game
  result.bidders = game.nameAll(live.market.deals.listBidders(player))
  result.suitors = game.nameAll(game.listSuitors(player))
  let complaint = live.askForComplaint(player, withQuiet = true)
  if complaint.isSome:
    result.complaint = live.market.player(player).summarizeComplaint(complaint.get)

proc readMember*(live: LiveMarket; game: Game; team: ClubId; id: PlayerId;
                 topic: SquadTopic): SquadMember =
  ## A player as a member of a team. While he is lent out, his season is that for the club where he
  ## plays now. So it is counted for this team, and then for the other one again.
  let (computer, memory) = (live.computer, live.computer.memory)
  proc count(club: Option[ClubId]) =
    memory.countSeason(id, club.get)
  let now = memory.readPlayer(id)
  let isLentOut = game.isLentOut(team, now)
  if isLentOut:
    computer.openCareer(id)
    count(now.club)
  result = SquadMember(id: id, player: memory.readPlayer(id))
  if topic == estimatedValue: result.value = live.estimateValue(id)
  if isLentOut: count(now.loanClub)
