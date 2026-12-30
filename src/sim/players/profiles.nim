## What players are compared by when one of them is made up after another.

import std/options
import ../games
import ../teams/formations

type
  Profile* = object
    nation*: Option[ClubId]
    ability*, potential*: int
    born*: Date
    region*: int ## of the world that his country is in
    positions*: array[Position, Fit]
    sides*: array[Side, Fit]
    attributes*: array[Attribute, int]
    morale*: int
  Others* = object
    ## All players, to pick from.
    count*: int
    look*: proc (id: PlayerId): Profile {.noSideEffect, gcsafe.}

const
  attributeLimits* = 1 .. 20 ## a number outside of them says that nobody knows
  keeperWeight = 500
  placeWeight = 20
  attributeWeight = 4
  unknownWeight = 100

func flank(profile: Profile): Fit = max(profile.sides[leftSide], profile.sides[rightSide])
  ## How well he plays on the outside, on either side.

func profile*(game: Game; id: PlayerId): Profile =
  template player: untyped = game.players[id]
  Profile(nation: player.nation, ability: player.ability, potential: player.potential,
          born: player.born, positions: player.positions, sides: player.sides,
          attributes: player.attributes, morale: player.morale,
          region: (if player.nation.isSome: game.clubs[player.nation.get].region else: 0))

func compare(own, other: int): int =
  ## How much two players differ in an attribute.
  if other notin attributeLimits: unknownWeight
  elif own in attributeLimits: attributeWeight * abs(own - other)
  else: 0

func difference*(own, other: Profile; otherFlank: Fit): int =
  ## How unlike two players are. Two goalkeepers are as like as can be.
  if own.positions[goalkeeper] == ownPlace and other.positions[goalkeeper] == ownPlace: return 0
  for position in Position:
    let weight = if position == goalkeeper: keeperWeight else: placeWeight
    result += weight * abs(own.positions[position] - other.positions[position])
  result += placeWeight * abs(own.sides[center] - other.sides[center])
  result += placeWeight * abs(own.flank - otherFlank)
  for attribute in Attribute:
    result += compare(own.attributes[attribute], other.attributes[attribute])
  result += compare(own.morale, other.morale)

func flankAfter*(profile: Profile; last: Fit): Fit =
  ## How well he plays on the outside, as the original compares it: for somebody who does not at all
  ## it takes the number of the one before.
  if profile.flank > 0: profile.flank else: last
