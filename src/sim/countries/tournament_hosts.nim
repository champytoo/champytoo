## Which country holds a World Cup or a European Championship.

import std/[options, sequtils]
import ../[games, random, teams]
import ../matches/grounds

const
  yearsBetween = 4
  worldCups = (first: 2002, hosts: @["Japan", "England", "Argentina", "Germany", "Brazil", "Spain",
                                     "Mexico"])
  europeanChampionships = (first: 2004, hosts: @["Italy", "Spain", "Norway", "Greece", "France",
                                                 "Portugal"])
    ## The original's lists. It ends in 2026.
  recentFinals = 3 ## Who held one of these does not get the next one.
  (largeGrounds, leastSeats) = (3, 30000) ## that a country needs to hold a tournament

func listPlannedHosts*(isWorldCup: bool): seq[string] =
  ## The countries that hold the tournaments one after the other, as far as it is planned.
  if isWorldCup: worldCups.hosts else: europeanChampionships.hosts

func findPlannedHost*(year: int; isWorldCup: bool): Option[string] =
  ## Who holds the tournament of a year, if that is planned.
  let first = if isWorldCup: worldCups.first else: europeanChampionships.first
  let (hosts, number) = (listPlannedHosts(isWorldCup), (year - first) div yearsBetween)
  if number in 0 .. hosts.high: some(hosts[number]) else: none(string)

func hasLargeGrounds(game: Game; country: ClubId): bool =
  ## Does it have enough of them, each in another town?
  var used: seq[ClubId]
  for _ in 1 .. largeGrounds:
    let ground = game.findHostGround(some(country), used)
    if ground.isNone or game.clubs[ground.get].seats < leastSeats: return false
    used.add ground.get
  true

func canHold(game: Game; country: ClubId; isWorldCup: bool): bool =
  template team: untyped = game.clubs[country]
  game.isNational(country) and not team.isUnder21 and
    (isWorldCup or team.continent == some(europe)) and game.hasLargeGrounds(country)

func drawHost*(game: Game; isWorldCup: bool; planned, past: seq[ClubId];
               random: var Random): ClubId =
  ## Draw who holds a tournament for which nobody is planned: one of those that were `planned` for
  ## the others, or any country with large grounds, but not one of the last in the `past`, which
  ## begins with the latest.
  let recent = past[0 ..< min(past.len, recentFinals)]
  var candidates = planned.filterIt(it notin recent)
  for id in game.clubs.ids:
    if id notin candidates and id notin recent and game.canHold(id, isWorldCup): candidates.add id
  candidates[random.below(candidates.len)]
