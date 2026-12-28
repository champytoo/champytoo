## What a day brings to players on loan, and to those whom their clubs would lend.

import ../players/reports
import hindrances, market

const
  adult = 18 ## the oldest that may still be a schoolboy
  endOfLoans = (month: 6, day: 1)

func isWatched(market: Market; player: Player): bool =
  ## Does a person lead one of his two clubs?
  market[player.club.get].isLedByHuman or market[player.loanClub.get].isLedByHuman

func passLoanDay*(market: var Market; id: PlayerId): Outcome =
  ## A club takes back whom another one lets play, as long as players may change clubs. He returns a
  ## day later. In June all return.
  template player: untyped = market.game.players[id]
  if not player.isOnLoan:
    if player.daysAfterLoan > 0: dec player.daysAfterLoan
    return
  let (club, loanClub) = (player.club.get, player.loanClub.get)
  if (market.today.month, market.today.day) == endOfLoans: player.loanUse = recalled
  result = Outcome()
  if player.loanUse == playing and market.country(market[club].country).isTransferWindowOpen:
    player.loanUse = recalled
    if not market[club].isLedByHuman and market[loanClub].isLedByHuman:
      result = isRecalled.reports(id, loanClub)
  elif player.loanUse == recalled:
    if market.isWatched(player):
      result = loanOver.reports(id, if market[club].isLedByHuman: club else: loanClub)
    result.aftermath = returnsFromLoan

func joinReserves*(market: Market; id: PlayerId): Outcome =
  ## A club of the computer gives its reserves whom it would lend.
  template player: untyped = market.game.players[id]
  let club = player.club.get
  let reserves = market.club(club).reserves
  result = Outcome()
  if player.transferStatus == forLoan and reserves.isSome and not market[club].isLedByHuman and
      market.askBoards(id, reserves.get, 0) == agreed:
    result.aftermath = joinsReserves

func leaveReserves*(market: Market; id: PlayerId): Outcome =
  ## Reserves lend nobody. They let go whom they do not need.
  template player: untyped = market.game.players[id]
  result = Outcome()
  if player.transferStatus == forLoan and market.club(player.club.get).isReserveTeam:
    result.aftermath = isReleased

func growUp*(market: var Market; id: PlayerId) =
  ## Schoolboys look for a club once they are old enough.
  template player: untyped = market.game.players[id]
  if player.club == market.game.schoolboy and market.age(player) > adult:
    player.club = market.game.freeTransfer
