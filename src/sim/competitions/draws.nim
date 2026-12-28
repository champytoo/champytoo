## Drawing teams out of a pot.

import std/sequtils
import ../[lists, random]
import competition_past

func drawOne*(teams: openArray[ClubId]; drawn: var seq[ClubId]; random: var Random;
              pot: openArray[ClubId]): ClubId =
  ## Draw a team that was not drawn yet and is in a pot, which means trying until it is one.
  doAssert teams.anyIt(it notin drawn and it in pot), "nobody is left who could be drawn"
  while true:
    result = teams[random.below(teams.len)]
    if result notin drawn and result in pot: break
  drawn.add result

func drawOne*(teams: openArray[ClubId]; drawn: var seq[ClubId]; random: var Random): ClubId =
  ## Draw a team that was not drawn yet.
  teams.drawOne(drawn, random, pot = teams)

func findPot*(teams, drawn: openArray[ClubId]; seeds: openArray[Seed]; level: int): seq[ClubId] =
  ## The teams of a level of seeds who are left, or those who are no seeds: at level 0, or if none
  ## of the level is left.
  let named = seeds.mapIt(it.team)
  if level > 0:
    for team in teams:
      if team notin drawn and team in seeds.seedsOf(level): result.add team
  if result.len == 0:
    for team in teams:
      if team notin named: result.add team

func drawOrder*(teams: openArray[ClubId]; random: var Random): seq[ClubId] =
  ## All teams in an order that chance decides.
  result = @[]
  for _ in teams: discard teams.drawOne(result, random)
