## What a player is called for the places on the pitch that suit him.

import std/[sequtils, strutils]
import ../sim/players
import ../sim/teams/positions
import languages

func mark(role: PlayingRole): string =
  case role
  of asSweeper: tr("SW", context = "a sweeper")
  of asDefender: tr("D", context = "a defender")
  of asDefensiveMidfielder: tr("DM", context = "a defensive midfielder")
  of asAttackingMidfielder: tr("AM", context = "an attacking midfielder")
  of asMidfielder: tr("M", context = "a midfielder")
  of asStriker: tr("S", context = "a striker")
  of asForward: tr("F", context = "a forward")

func mark(side: Side): string =
  case side
  of rightSide: tr("R", context = "the right side")
  of leftSide: tr("L", context = "the left side")
  of center: tr("C", context = "the centre")

func name(role: PlayingRole): string =
  case role
  of asSweeper: tr"Sweeper"
  of asDefender: tr"Defender"
  of asDefensiveMidfielder: tr"Defensive Midfielder"
  of asAttackingMidfielder: tr"Attacking Midfielder"
  of asMidfielder: tr"Midfielder"
  of asStriker: tr"Striker"
  of asForward: tr"Forward"

func name(side: Side): string =
  case side
  of rightSide: tr("Right", context = "a side of the pitch")
  of leftSide: tr("Left", context = "a side of the pitch")
  of center: tr("Centre", context = "a side of the pitch")

func isGoalkeeper(player: Player): bool = player.positions[goalkeeper] == ownPlace

func describePositions*(player: Player): string =
  ## All in a few letters, such as `GK`, `D/DM C` or `S C`.
  if player.isGoalkeeper: tr("GK", context = "a goalkeeper")
  else: player.listRoles.mapIt(it.mark).join("/") & " " & player.listSides.mapIt(it.mark).join

func spellPositions*(player: Player): string =
  ## The same in words, such as `Defender/Midfielder (Right/Centre)`.
  if player.isGoalkeeper: tr"Goalkeeper"
  else: player.listRoles.mapIt(it.name).join("/") & " (" &
    player.listSides.mapIt(it.name).join("/") & ")"
