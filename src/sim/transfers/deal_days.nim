## How a deal goes on from day to day.

import std/[options, sequtils]
import ../[games, teams]
import deals, shortlists

const
  quietDays = {saturday, sunday} ## nobody does business then, unless it is urgent
  wagePoints = 20.0 ## that twice the wage is worth, or half of it costs, to a player
  mostLostPoints = 25.0
  mostWonPoints = 50.0

func isLastTransferDay(game: Game; club: ClubId): bool =
  ## Can players only today still come to the country of a club, or go?
  let nation = game.clubs[club].nation
  nation.isSome and game.clubs[nation.get].isLastTransferDay

func hasToEndToday*(game: Game; deal: Deal): bool =
  ## Is it the last day for it, in the country of his club or of one that wants him?
  let seller = game.players[deal.player].club.get
  seller notin game.waysOut and game.isLastTransferDay(seller) or
    deal.bids.anyIt(game.isLastTransferDay(it.club))

func isResting*(game: Game; deal: Deal): bool = game.weekday in quietDays and not deal.isUrgent
  ## Does nothing happen today?

func isDue*(deal: Deal; stage: DealStage): bool = deal.waits[stage] == 0 or deal.isUrgent
  ## Is the time to think about it over?

proc passDay*(deal: var Deal; stage: DealStage) =
  deal.waits[stage] = max(deal.waits[stage] - 1, 0)

func findListener*(game: Game; deal: Deal): Option[ClubId] =
  ## The team of a person who hears what comes of it: one that wants the player, his own, the one
  ## that has him on loan, or one that has him on its shortlist.
  template isHuman(club: Option[ClubId]): bool = club.isSome and game.isLedByHuman(club.get)
  template player: untyped = game.players[deal.player]
  for bid in deal.bids:
    if some(bid.club).isHuman: return some(bid.club)
  if player.club.isHuman: return player.club
  if player.isOnLoan and player.loanClub.isHuman: return player.loanClub
  for id, club in game.clubs:
    if club.findOnShortlist(deal.player).isSome and game.isLedByHuman(id): return some(id)
  none(ClubId)

func weighWage*(old, offered: float): int =
  ## How much a player gains by another wage, in points like those for how good a club is.
  func points(more, less: float): float = more * wagePoints / max(less, 1) - wagePoints
  if old >= offered: -int(min(points(old, offered), mostLostPoints))
  else: int(min(points(offered, old), mostWonPoints))

func countTalks*(game: Game; deals: seq[Deal]; club: ClubId): int =
  ## About how many players a club is in talks, its own among them.
  result = 0
  for deal in deals:
    if game.players[deal.player].club == some(club): inc result
    result += deal.bids.countIt(it.club == club)
