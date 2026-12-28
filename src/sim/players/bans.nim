## Whether a player is banned from a kind of matches.

import std/options
import ../[calendar, games, players]

type BanState* = enum
  notBanned
  bannedLater ## the matches that he will miss are from some day on
  bannedNow

func state*(ban: Ban; today: Date): BanState =
  if ban.matches == 0: notBanned
  elif ban.start.isSome and today < ban.start.get: bannedLater
  else: bannedNow

func banKind*(competition: Competition): BanKind =
  ## Which bans count there.
  case competition.kind
  of league, domesticCup: domesticBan
  of european: europeanBan
  of international: internationalBan

func ban*(player: var Player; kind: BanKind; forPoints, forRedCard: int; today: Date) =
  ## Let him miss so many matches more. At home he may still play in the next two weeks.
  const daysOfGrace = 14
  template ban: untyped = player.bans[kind]
  ban.isForPoints = forPoints > 0
  ban.isForRedCard = forRedCard > 0
  ban.latest = forPoints + forRedCard
  ban.matches += ban.latest
  ban.isAnnounced = false
  ban.start = none(Date)
  if kind == domesticBan:
    var start = today
    for _ in 1 .. daysOfGrace: start = start.dayAfter
    ban.start = some(start)

func serve*(ban: var Ban) =
  ## He has missed a match.
  dec ban.matches
  if ban.matches == 0: ban.isOver = true
