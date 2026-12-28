## Bugs of the original's page of a player that the port does not have.
##
## Needs nothing of the original.

import std/[options, sequtils]
import sim/[careers, games]
import ui/[page, player, player_skills]
import suites

const oneSeason = CareerSeason(year: 1997, club: some(ClubId(592)))

suite "bugs of the page of a player":
  test "a career that fills its page has no empty one after it":
    func count(seasons: int; hasEmptyPage: bool): int =
      CareerView(career: repeat(oneSeason, seasons), hasEmptyPage: hasEmptyPage).pageCount
    check [count(0, false), count(12, false), count(13, false), count(24, false)] == [1, 1, 2, 2]
    check [count(0, true), count(11, true), count(12, true), count(24, true)] == [1, 1, 2, 3]

  test "the worst form and morale have names":
    let page = newPage(default(Lettering))
    for hidesWorstMood in [false, true]:
      var shown = page
      shown.addPlayerSkills(games.Player(), age = 20, hidesWorstMood)
      for mood in ["Very Poor", "Very Low"]:
        check shown.strokes.anyIt(it.kind == textStroke and it.text == mood) != hidesWorstMood
