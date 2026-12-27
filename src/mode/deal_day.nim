## One day of a deal: what all who take part in it work with.

import std/options
import ../sim/deal_days
import ../ui/[display, names]
import transfer_office
export deal_days

type
  DealDay* = object
    display*: Display
    office*: TransferOffice
    game*: Game ## as it was when somebody last decided something on a page
    number*: int ## of the deal
    deal*: Deal

template player*(day: DealDay): untyped = day.game.players[day.deal.player]

func seller*(day: DealDay): ClubId = day.player.club.get

func isReleased*(day: DealDay): bool = day.player.transferStatus == released

func isHuman*(day: DealDay; club: ClubId): bool = day.game.isLedByHuman(club)

func listener*(day: DealDay): Option[ClubId] = day.game.findListener(day.deal)

func place*(day: DealDay; bid: int): BidPlace = BidPlace(deal: day.number, bid: bid)

func clubName*(day: DealDay; club: ClubId): string = day.game.clubs[club].englishLongName

proc readDeal*(day: var DealDay) = day.deal = day.office.readDeal(day.number)
  ## Look again after somebody else has changed it.

proc readAll*(day: var DealDay) =
  ## The same after something else may have changed too.
  day.game = day.office.readGame
  day.readDeal

proc store*(day: DealDay) = day.office.storeDeal(day.number, day.deal)

proc finish*(day: DealDay): bool {.discardable.} =
  ## Leave the bids behind that came to nothing. Returns whether the deal goes on.
  day.store
  day.office.dropFinishedBids(day.number)

proc tell*(day: DealDay; team: ClubId; title, text: string) =
  day.display.tell(Message(team: team, title: title, text: text))

proc tellListener*(day: DealDay; title, text: string) =
  ## Tell the person who is interested in the player, if there is one.
  let listener = day.listener
  if listener.isSome: day.tell(listener.get, title, text)

func describeStay*(day: DealDay): string =
  ## What it means that nothing comes of the deal.
  if day.isReleased: "stays on a free transfer." else: "stays at " & day.clubName(day.seller) & "."

func describeRejection*(names: seq[string]): string =
  ## That a player does not want to join some clubs.
  "rejected the move" & (if names.len > 1: "s" else: "") & " to " & names.joinNames

proc announceStay*(day: DealDay; team: ClubId) =
  ## Tell a team that the player does not go.
  day.tell(team, day.player.secondName & " Stays",
           day.player.fullName & " " & day.describeStay)

proc announceRejection*(day: DealDay; names: seq[string]) =
  ## Say that he wants to join none of the clubs that would have him.
  day.tellListener(day.player.secondName & " Rejects",
                   day.player.fullName & " has " & names.describeRejection & ". He " &
                     day.describeStay)
