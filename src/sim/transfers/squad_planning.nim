## What a computer's club does to have a better squad: whom it wants to buy, and to sell.

import std/sequtils
import ../[random, swap_sorting]
import market, offers, reinforcements
export ReleasePlayer

type Plan* = enum
  ## What a club thinks about.
  everything, whomToSell, whomToBuy

func rankSquad(market: Market; club: ClubId): seq[PlayerId] =
  ## The players of a club: first the eleven who have played most and then the next eleven, the best
  ## first in each group, and then the rest.
  const (groupSize, groups) = (11, 2)
  for i in 0 ..< market.club(club).squadSize: result.add market.club(club).squad[i].get
  result.sortByWorth(result.mapIt(market.player(it).settled))
  for group in 0 ..< groups:
    let start = group * groupSize
    if start > result.high: return
    let last = min(start + groupSize, result.len) - 1
    let levels = result[start .. last].mapIt(market.judgeLevel(club, market.player(it)))
    result.toOpenArray(start, last).sortByWorth(levels)

func planSquad*(market: var Market; club: ClubId; plan: Plan; release: ReleasePlayer;
                random: var Random) =
  ## Let a club think about its players, and about those of others.
  let squad = market.rankSquad(club)
  if plan != whomToBuy: market.offerPlayers(club, squad, release, random)
  if plan == whomToSell: return
  # If it has just released somebody, the original forgets the last ones and not him.
  let left = if miscountedSquads in market.kept: squad[0 ..< market.club(club).squadSize]
             else: squad.filterIt(market.player(it).club == some(club))
  market.findReinforcements(club, left, random)
