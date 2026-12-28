## A game with the leagues of all nine countries, where the original has room for three.
##
## Needs nothing of the original.

import std/[options, os, sequtils]
import io/official_files
import play/doors
import play/days/[everybody, football_year, world_year]
import sim/[games, teams]
import sim/competitions/leagues
import sim/managers/manager_tables
import ui/[bars, competition_menus, game_fonts, letters, main_menu, start_menu]
import world/[creation, saved_games, soundness, worlds]
import invented_files, own_games, quiet_display, suites
from folders import newFolder

const
  everywhere = {Country.low .. Country.high}
  (slot, someClub) = (1, 1)
  names = ["", "Ada", "Lovelace"]
  wanders = 150

func countManaged(game: Game): tuple[clubs, managed: int] =
  result = (0, 0)
  for id, club in game.clubs:
    if game.isPlayed(id) and not club.isNational:
      inc result.clubs
      result.managed += ord(club.manager.isSome)

proc create(leagues: set[Country]): World =
  create(NewWorld(leagues: leagues, random: Random(state: 1997),
                  readOfficial: openOfficial(inventedFolder)))

suite "a game with more leagues than the original can have":
  test "goes through a whole season, and can be saved":
    let world = create(everywhere)
    let doors = newDoors()
    doors.enterHallOfFame = proc (people: seq[BestManager]) = discard
    let year = world.newPeople(newQuietDisplay(readGameFonts().measure)).newWorldYear(doors)
    year.goOnAfterStart(isSavedGame = false)
    while world.game.seasonsBegun < 2:
      try: year.playStep
      except UnfinishedStep: year.goOn(year.nextStep.get)
    check world.findFault == ""
    for country, league in world.game.leagues:
      for division in league.divisions: check world.campaigns[division].finals.len > 0
    let file = newFolder() / "saved"
    world.save("Everywhere", file)
    check restore(file).game.countLeagues == everywhere.len

  test "has more managers, so that as many clubs have one as with three leagues":
    let (few, many) = (create({england, italy, spain}).game, create(everywhere).game)
    check few.managers.len < many.managers.len
    check many.countManaged.clubs - many.countManaged.managed <= many.countManaged.clubs div 10

  test "has a place for each country in the menus, and any page can be opened":
    let folder = newFolder()
    let withoutLeague = @[startTargets[newGameItem], doneTarget, doneTarget]
    let withAll = @[startTargets[newGameItem]] & toSeq(0 ..< leaguesInOrder.len) & doneTarget
    let played = folder.playUntilClosed(newAutosave(folder / "autosave"), names,
      withoutLeague & withAll & @[slot, someClub, yesTarget, doneTarget, ord(competitionsItem),
                                  ord(portugueseTopic)],
      wanders = wanders, skipsNews = true, gameFolder = inventedFolder)
    check played.world.game.countLeagues == everywhere.len
    check played.clicker.findPages("must have at least one league").len > 0
    check played.clicker.findPages("Game With Nine Leagues").len > 0
    check played.clicker.findPages("Portuguese Competition").len > 0
