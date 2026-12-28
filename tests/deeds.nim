## What the persons in a world have really done, read from the game itself: clicks alone do not tell
## whether anything came of them.

import std/[options, sequtils, sets, strutils]
import sim/[games, teams]
import world/worlds except Player

type
  Deed* = enum
    ## What came of it, for a team that a person leads.
    bought, sold, borrowed, lent, exchangedToBuy, exchangedToSell, tookForNothing, lostForNothing
    loanToUsEnded, loanFromUsEnded, contractRenewed, friendlyArranged, friendlyCalledOff
    teamTaken, teamLeft, holidayBegun, holidayEnded, dayAway
    rivalBid ## for each day on which several persons want the same player
  Deeds* = array[Deed, int] ## how often
  Contracts = object
    ## Of a player.
    club: Option[ClubId]
    loanClub: Option[ClubId]
    ends: Option[Date]
  Moment* = object
    ## What of a world the next one is compared with.
    led: HashSet[ClubId]
    away: HashSet[ManagerId]
    contracts: seq[Contracts]
    transfers: HashSet[string]
    friendlies: HashSet[string]

func listLed(game: Game): HashSet[ClubId] =
  result = initHashSet[ClubId]()
  for id in game.clubs.ids:
    if game.findHuman(id).isSome: result.incl id

func listFriendlies(world: World; teams: HashSet[ClubId]): HashSet[string] =
  ## Those that are still to come.
  result = initHashSet[string]()
  var date = world.game.today.get
  for _ in 0 ..< 120:
    for team in teams:
      for fixture in world.calendar.fixturesOn(date, some(team)):
        if fixture.competition in world.game.friendlies: result.incl $(date, fixture.teams)
    date = date.dayAfter

func describe(transfer: Transfer): string =
  $(transfer.date, transfer.player, transfer.oldClub, transfer.newClub, transfer.kind)

proc look*(world: World): Moment =
  template game: untyped = world.game
  result = Moment(led: game.listLed)
  for human in game.humans.items:
    if human.isOnHoliday: result.away.incl human.manager
  for player in game.players.items:
    result.contracts.add Contracts(club: player.club, ends: player.contractEnds,
      loanClub: if player.isOnLoan: player.loanClub else: none(ClubId))
  for transfer in world.transfers: result.transfers.incl transfer.describe
  result.friendlies = world.listFriendlies(result.led)

proc noteTransfers(deeds: var Deeds; world: World; before: Moment) =
  for transfer in world.transfers:
    if transfer.describe in before.transfers: continue
    let (isBuyer, isSeller) = (transfer.newClub in before.led, transfer.oldClub in before.led)
    let isFree = transfer.kind in {withoutFee, contractEnding, asPlayerManager}
    if isBuyer: inc deeds[if transfer.kind == onLoan: borrowed elif isFree: tookForNothing
                          else: bought]
    if isSeller: inc deeds[if transfer.kind == onLoan: lent elif isFree: lostForNothing else: sold]
    if transfer.exchanges > 0 and isBuyer: inc deeds[exchangedToBuy]
    if transfer.exchanges > 0 and isSeller: inc deeds[exchangedToSell]

proc noteContracts(deeds: var Deeds; before, now: Moment) =
  for id, old in before.contracts:
    if id > now.contracts.high or old.club.isNone: continue
    let new = now.contracts[id]
    if old.loanClub.isSome and new.loanClub.isNone:
      if old.loanClub.get in before.led: inc deeds[loanToUsEnded]
      if old.club.get in before.led: inc deeds[loanFromUsEnded]
    if old.club == new.club and old.club.get in before.led and old.ends != new.ends and
        new.ends.isSome: inc deeds[contractRenewed]

proc note*(deeds: var Deeds; world: World; before: Moment) =
  ## Count what has happened since then.
  let now = world.look
  deeds.noteTransfers(world, before)
  deeds.noteContracts(before, now)
  deeds[teamTaken] += len(now.led - before.led)
  deeds[teamLeft] += len(before.led - now.led)
  deeds[holidayBegun] += len(now.away - before.away)
  deeds[holidayEnded] += len(before.away - now.away)

proc noteDay*(deeds: var Deeds; world: World) =
  ## Count who was on holiday on one more day, and who wants the same player as somebody else.
  for human in world.game.humans.items:
    if human.isOnHoliday: inc deeds[dayAway]
  for deal in world.deals:
    if deal.bids.countIt(world.game.isLedByHuman(it.club)) > 1: inc deeds[rivalBid]

proc noteFriendlies*(deeds: var Deeds; world: World; before: Moment) =
  ## The same for matches that were arranged or called off since then. The computer arranges some
  ## too, so this is only for the time that somebody is in the main menu.
  let now = world.listFriendlies(before.led)
  deeds[friendlyArranged] += len(now - before.friendlies)
  deeds[friendlyCalledOff] += len(before.friendlies - now)

func describe*(deeds: Deeds): string =
  ## Those that never happened too.
  result = ""
  for deed, count in deeds: result.add align($count, 5) & "  " & $deed & "\n"
