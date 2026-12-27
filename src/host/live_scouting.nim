## What a team can learn of players and do about them, by the rules of the market.

import std/options
import ../io/[layouts, records]
import ../mode/scouting
import ../sim/[games, hindrances, joining, market, random, scouts, search, selling, shortlists,
               worth]
import guest_memory, layout, live_market

type LiveScouting = ref object of Scouting
  live: LiveMarket

const
  (bestScout, whimCount) = (20, 256)

  # The original keeps the last search as long as the program runs. The port's own form of it is in
  # the same place, so that a snapshot has it too. It begins with a number that tells it apart.
  lastSearch = 0x97F5A0'u32.listed
  lastSearchSize = 0xB4
  ownForm = 2'u8

proc newScouting*(live: LiveMarket; team: ClubId): Scouting = LiveScouting(live: live, team: team)

template memory(scouting: LiveScouting): GuestMemory = scouting.live.computer.memory

method readGame(scouting: LiveScouting): Game =
  scouting.live.open
  scouting.live.market.game

method estimateValue(scouting: LiveScouting; player: PlayerId): float =
  scouting.live.ask:
    market.estimateWorth(player, WorthOf.asked, some(scouting.team), random)

method isAvailable(scouting: LiveScouting; player: PlayerId): bool =
  scouting.live.askSeller(Enquiry(player: player, buyer: scouting.team)).isNone

method wouldCome(scouting: LiveScouting; player: PlayerId): bool =
  scouting.live.ask:
    market.findReluctance(Invitation(player: player, buyer: scouting.team,
      isLoan: market.player(player).transferStatus == forLoan)).isNone

method advise(scouting: LiveScouting; scout: int; player: PlayerId): Option[Advice] =
  scouting.live.ask: market.askScout(scouting.team, scout, player)

method findStanding(scouting: LiveScouting; player: PlayerId): Standing =
  let hindrance = scouting.live.ask:
    market.findHindrance(Approach(player: player, buyer: scouting.team))
  case hindrance
  of windowClosed: outOfReach
  of hasOwnBid: hasBid
  of nothingHinders, alreadyLoaned, sameDivision, tooManyLoans, unusedHindrance, isInExchange,
      replacesSame, isExchangedForSame, hasOthersBid, isInOthersExchange: ordinary

method countFunds(scouting: LiveScouting): float = scouting.live.ask: market[scouting.team].funds

method hireScout(scouting: LiveScouting; scout: int) =
  ## He is as good as chance will have it.
  var club = scouting.live.ask: market.club(scouting.team)
  club.scouts[scout] = scouting.live.ask:
    Scout(skill: 1 + random.below(bestScout), whim: random.below(whimCount))
  scouting.live.store(scouting.team, club)

method takeOffShortlist(scouting: LiveScouting; player: PlayerId) =
  scouting.live.change(proc (market: var Market; random: var Random) =
    market.game.dropFromShortlist(scouting.team, player))

proc openLastSearch(memory: GuestMemory; isWriting: bool): Record =
  openRecord(memory.place(lastSearch, lastSearchSize), lastSearchSize, isWriting)

method recall(scouting: LiveScouting): Option[Criteria] =
  if scouting.memory.read(lastSearch, uint8) != ownForm: return none(Criteria)
  var criteria: Criteria
  scouting.memory.openLastSearch(isWriting = false).exchange(criteria)
  some(criteria)

method remember(scouting: LiveScouting; criteria: Criteria) =
  var kept = criteria
  scouting.memory.write(lastSearch, ownForm)
  scouting.memory.openLastSearch(isWriting = true).exchange(kept)
