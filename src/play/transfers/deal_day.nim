## One day of a deal: what all who take part in it work with.

import std/options
import ../../sim/transfers/deal_days
import ../../ui/[display, languages, names]
import trade
export deal_days

type
  DealDay* = object
    display*: Display
    trade*: Trade
    number*: int ## of the deal
    deal*: Deal

template game*(day: DealDay): untyped = day.trade.game

template player*(day: DealDay): untyped = day.game.players[day.deal.player]

func seller*(day: DealDay): ClubId = day.player.club.get

func isReleased*(day: DealDay): bool = day.player.transferStatus == released

func isHuman*(day: DealDay; club: ClubId): bool = day.game.isLedByHuman(club)

func listener*(day: DealDay): Option[ClubId] = day.game.findListener(day.deal)

func place*(day: DealDay; bid: int): BidPlace = BidPlace(deal: day.number, bid: bid)

func clubName*(day: DealDay; club: ClubId): string = day.game.clubs[club].englishLongName

proc readDeal*(day: var DealDay) = day.deal = day.trade.deals[day.number]
  ## Look again after somebody else has changed it.

proc readAll*(day: var DealDay) =
  ## The same after something else may have changed too.
  day.trade.look
  day.readDeal

proc store*(day: DealDay) = day.trade.storeDeal(day.number, day.deal)

proc finish*(day: DealDay): bool {.discardable.} =
  ## Leave the bids behind that came to nothing. Returns whether the deal goes on.
  day.store
  day.trade.dropFinishedBids(day.number)

proc tell*(day: DealDay; team: ClubId; title, text: string) =
  day.display.tell(Message(team: team, title: title, text: text))

proc tellListener*(day: DealDay; title, text: string) =
  ## Tell the person who is interested in the player, if there is one.
  let listener = day.listener
  if listener.isSome: day.tell(listener.get, title, text)

proc announceStay*(day: DealDay; team: ClubId) =
  ## Tell a team that the player does not go.
  let name = day.player.fullName
  day.tell(team, tr("{player} Stays", player = day.player.secondName),
           if day.isReleased: tr("{player} stays on a free transfer.", player = name)
           else: tr("{player} stays at {club}.", player = name, club = day.clubName(day.seller)))

proc announceRejection*(day: DealDay; names: seq[string]) =
  ## Say that he wants to join none of the clubs that would have him.
  let news = trCount(names.len, "{player} has rejected the move to {clubs}.",
                     "{player} has rejected the moves to {clubs}.", player = day.player.fullName,
                     clubs = names.joinNames)
  let consequence = if day.isReleased: tr"He stays on a free transfer."
                    else: tr("He stays at {club}.", club = day.clubName(day.seller))
  day.tellListener(tr("{player} Rejects", player = day.player.secondName),
                   news & " " & consequence)
