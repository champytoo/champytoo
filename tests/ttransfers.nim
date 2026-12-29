## What a list of transfers shows, by the port alone. `tworldtransferlists.nim` compares the lists
## with the original's.
##
## Needs nothing of the original.

import std/[options, sets, strutils]
import play/transfers/transfers
import sim/games
import sim/transfers/transfers
import ui/[display, lettering, page, page_parts]
import invented_worlds, suites

const
  firstPlayerControl = 10
  manyTexts = 1000

type Reader = ref object of Display
  ## Somebody who goes from a list to the page of a player and comes back. Meanwhile the club has
  ## changed, as it does when they put the player on the transfer list.
  game: ref Game
  team: ClubId
  titles: HashSet[string]
  others: seq[string]
  asked: int

method show(reader: Reader; page: Page) =
  for stroke in page.strokes:
    if stroke.kind == textStroke and stroke.size == title: reader.titles.incl stroke.text

method ask(reader: Reader; ignored: Option[int]): int =
  inc reader.asked
  if reader.asked > 1: return doneTarget
  var club = reader.game.clubs[reader.team]
  club.englishLongName = club.englishLongName & "" # a text of its own, as after a visit there
  reader.game.clubs[reader.team] = club
  for _ in 1 .. manyTexts: reader.others.add repeat('x', club.englishLongName.len) # in the old room
  firstPlayerControl

suite "the lists of transfers":
  test "give each month its right year":
    const today = CalendarMonth(year: 1998, month: 3)
    for (steps, step, month, year) in [(1, 1, 4, 1997), (9, 1, 12, 1997), (10, 1, 1, 1998),
                                       (12, 1, 3, 1998), (2, -1, 1, 1998), (3, -1, 12, 1997),
                                       (11, -1, 4, 1997)]:
      var shown = today
      for _ in 1 .. steps: shown = turnMonth(today, shown, step)
      check shown == CalendarMonth(year: year, month: month)

suite "a list of transfers that stays open":
  test "keeps the name of the club while the club changes":
    let (world, game) = (newInventedWorld(), new Game)
    let team = world.clubsOf(englishPremier)[0]
    game[] = world.game
    let name = game.clubs[team].englishLongName & ""
    game.clubs[team].englishLongName = name & "" # which has no more room than it needs
    let reader = Reader(lettering: readGameFonts().measure, game: game,
                        team: team)
    reader.showTeamTransfers(game[], @[], reader.team)
    check reader.titles == [name].toHashSet
