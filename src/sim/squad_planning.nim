## What a computer's club does to have a better squad: whom it wants to buy, and to sell.

import market, offers, random, reinforcements, swap_sorting
export ReleasePlayer

type Plan* = enum
  ## What a club thinks about.
  everything, whomToSell, whomToBuy

func rankSquad(market: Market; club: ClubId): seq[PlayerId] =
  ## The players of a club: first the eleven who have played most and then the next eleven, the best
  ## first in each group, and then the rest.
  const (groupSize, groups) = (11, 2)
  for i in 0 ..< market.club(club).squadSize: result.add market.club(club).squad[i].get
  result.sortBySwapping(proc (one, other: PlayerId): bool =
    market.player(one).settled > market.player(other).settled)
  for group in 0 ..< groups:
    let start = group * groupSize
    if start > result.high: return
    result.toOpenArray(start, min(start + groupSize, result.len) - 1).sortBySwapping(
      proc (one, other: PlayerId): bool =
        market.judgeLevel(club, market.player(one)) > market.judgeLevel(club, market.player(other)))

func planSquad*(market: var Market; club: ClubId; plan: Plan; release: ReleasePlayer;
                random: var Random) =
  ## Let a club think about its players, and about those of others.
  let squad = market.rankSquad(club)
  if plan != whomToBuy: market.offerPlayers(club, squad, release, random)
  if plan == whomToSell: return
  # If it has just released somebody, the original forgets the last ones and not him.
  let left = min(squad.len, market.club(club).squadSize)
  market.findReinforcements(club, squad[0 ..< left], random)
