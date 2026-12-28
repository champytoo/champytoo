## What the original does wrongly when it creates a game, and the port does not.
##
## Needs nothing of the original.

import std/[options, sequtils]
import sim/teams
import invented_worlds, suites

const
  lastYear = 1996 ## of a career before the game
  mostNew = 0.3 ## of all managers

func countNewManagers(game: Game): int =
  ## Of clubs, not of countries.
  result = 0
  for club in game.clubs.items:
    if not club.isNational and club.matchesToProve > 0: inc result

func countPasts(world: World): int =
  ## How many players with only one name have a past?
  result = 0
  for id, player in world.game.players:
    if player.firstName == "" and world.playerAnnals[id].career.len > 0: inc result

func winnerOf(world: World; name: string; year: int): string =
  ## Who won a competition in a year.
  for id, competition in world.game.competitions:
    if competition.name != name: continue
    for final in world.campaigns[id].finals:
      if final.year == year: return world.game.clubs[final.winner.get].englishLongName
  ""

func hasRightYears(world: World): bool =
  ## Does every career end in the last season before the game, with one season for each year?
  for annals in world.playerAnnals.items:
    for i, season in annals.career:
      if season.year != lastYear - i: return false
  world.playerAnnals.items.anyIt(it.career.len > 0)

suite "bugs of a new game":
  test "are fixed for those with only one name, and for clubs with nearly the same one":
    const (cup, year) = ("Taça de Portugal", 1995)
    let world = newInventedWorld({spain, portugal})
    check world.countPasts > 0
    check newInventedWorld({spain, portugal}, kept = {lostCareers}).countPasts == 0
    check world.winnerOf(cup, year) == "Sporting Lisbon"
    let before = newInventedWorld({spain, portugal}, kept = {mixedUpClubs})
    check before.winnerOf(cup, year) == "Sporting Lanterns"

  test "are fixed for the dates of managers and the years of players":
    let world = newInventedWorld({italy})
    let count = world.game.countNewManagers
    check count > 0 and float(count) < mostNew * float(world.game.managers.len)
    check newInventedWorld({italy}, kept = {mixedUpStartDates}).game.countNewManagers == 0
    check world.hasRightYears
    check not newInventedWorld({italy}, kept = {wrongCareerYears}).hasRightYears
