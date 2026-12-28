## What a match leaves with the players who took part and with their clubs.

import std/options
import ../clubs/club_records
import contests, reactions, season_counts

type
  Backgrounds* = array[MatchSide, array[1 .. shirtCount, Background]]
  RecordBooks* = array[MatchSide, ClubRecords]

func findBest(contest: Contest): Option[Performance] =
  ## The man of the match.
  if contest.match.bestTeam.isNone or contest.match.bestShirt == 0: return
  let side = contest.match.findSide(contest.match.bestTeam.get)
  let shirt = contest.match.bestShirt
  if side.isSome:
    let wearer = contest.clubOf(side.get).shirts[shirt].wearer
    if wearer.isSome: return some(Performance(player: wearer.get, side: side.get, shirt: shirt))
  none(Performance)

func settle*(contest: var Contest; backgrounds: var Backgrounds; books: var RecordBooks) =
  ## Let the match count.
  let isCounted = not contest.isFriendly
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let performance = contest.findPerformance(side, shirt)
      if performance.isNone: continue
      contest.rejoice(performance.get)
      contest.count(performance.get)
      contest.react(performance.get, backgrounds[side][shirt])
      if isCounted: books[side].notePerformance(contest, performance.get)
    if isCounted: books[side].noteAverages(contest, side)
  let best = contest.findBest
  if isCounted and best.isSome: books[best.get.side].noteBest(contest, best.get)
