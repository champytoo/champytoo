## Whether a player is banned from a kind of matches.

import std/options
import calendar, games, players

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
