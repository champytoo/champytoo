## What the original does wrongly when it creates a game, and the port does not.

import std/options
import io/official_files
import sim/[games, teams]
import suites
import world/[creation, worlds]
from player import gameFolder

proc createWithoutBugs(leagues: set[Country]): World =
  create(NewWorld(leagues: leagues, random: Random(state: 1),
                  readOfficial: openOfficial(gameFolder)))

func countNewManagers(game: Game): int =
  ## Of clubs, not of countries.
  result = 0
  for club in game.clubs.items:
    if not club.isNational and club.matchesToProve > 0: inc result

func knowsPast(world: World; name, club: string): bool =
  ## Is there a past season of somebody with only one name?
  for id, somebody in world.game.players:
    if somebody.secondName == name and world.game.clubs[somebody.club.get].longName == club:
      return world.playerAnnals[id].career.len > 0
  false

func winnerOf(world: World; name: string; year: int): string =
  ## Who won a competition in a year.
  for id, competition in world.game.competitions:
    if competition.name != name: continue
    for final in world.campaigns[id].finals:
      if final.year == year: return world.game.clubs[final.winner.get].englishLongName
  ""

func lastSeasonOf(world: World; name: string): int =
  ## The latest year in the past of somebody.
  for id, player in world.game.players:
    if player.secondName == name: return world.playerAnnals[id].career[0].year
  0

suite "bugs of a new game":
  test "are fixed for those with only one name, and for clubs with nearly the same one":
    let world = createWithoutBugs({spain, portugal})
    check world.game.countNewManagers > 50
    check world.knowsPast("Juninho", "Atletico Madrid")
    check world.winnerOf("Taça de Portugal", year = 1995) == "Sporting Lisbon"
  test "are fixed for the dates of managers and the years of players":
    let world = createWithoutBugs({italy})
    check world.game.countNewManagers > 50
    for name in ["Stroppa", "Visentin", "Stewart"]: check world.lastSeasonOf(name) == 1996
    for annals in world.playerAnnals.items:
      for season in annals.career: check season.year in 1901 .. 1997
