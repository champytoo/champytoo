## What people are told about the bans of their players.

import std/options
import ../transfers/market
import bans, reports

const weekend = {sunday, saturday} ## when nobody writes letters

func teamToTell(market: Market; player: Player; kind: BanKind): Option[ClubId] =
  case kind
  of domesticBan, europeanBan: market.clubToTell(player)
  of internationalBan:
    if market[player.nation.get].isLedByHuman: player.nation else: none(ClubId)

func report(market: Market; id: PlayerId; kind: BanKind; what: ReportKind): Outcome =
  ## Something about a ban, for whom it concerns.
  let told = market.teamToTell(market.player(id), kind)
  if told.isNone: return
  result = what.reports(id, told.get)
  result.report.get.ban = kind

func announceBan*(market: var Market; id: PlayerId; kind: BanKind): Outcome =
  ## A new ban is known a day later, or after the weekend.
  template ban: untyped = market.game.players[id].bans[kind]
  if ban.state(market.today) == notBanned or ban.isAnnounced or market.game.weekday in weekend:
    return
  ban.isAnnounced = true
  market.report(id, kind, if ban.matches == ban.latest: suspended else: suspendedLonger)

func beginBan*(market: Market; id: PlayerId; kind: BanKind): Outcome =
  template ban: untyped = market.game.players[id].bans[kind]
  if ban.state(market.today) != notBanned and ban.start == some(market.today):
    market.report(id, kind, suspensionBegun)
  else: Outcome()

func endBan*(market: var Market; id: PlayerId; kind: BanKind): Outcome =
  template ban: untyped = market.game.players[id].bans[kind]
  if not ban.isOver: return
  ban.isOver = false
  market.report(id, kind, suspensionOver)
