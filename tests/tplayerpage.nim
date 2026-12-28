## The page of a player: bugs of the original that the port does not have, and colors for skills.
##
## Needs nothing of the original.

import std/[algorithm, options, sequtils, strutils]
import sim/games
import sim/players/careers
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
    let page = newPage(new(Lettering))
    for hidesWorstMood in [false, true]:
      var shown = page
      shown.addPlayerSkills(games.Player(), age = 20, hidesWorstMood)
      for mood in ["Very Poor", "Very Low"]:
        check shown.strokes.anyIt(it.kind == textStroke and it.text == mood) != hidesWorstMood

suite "the colors of skills":
  func colorsOf(attribute: Attribute; label: string; hasColors: bool): seq[PaletteColor] =
    ## What color the number at a label has when it is 1, 5, 6, 10, 11, 15, 16 and 20.
    result = @[]
    for skill in [1, 5, 6, 10, 11, 15, 16, 20]:
      var player = games.Player()
      player.attributes[attribute] = skill
      var page = newPage(new(Lettering))
      page.addPlayerSkills(player, age = 25, hidesWorstMood = false, hasColors)
      let texts = page.strokes.filterIt(it.kind == textStroke and it.color != photoBlack)
      for i, text in texts:
        if text.text.strip == label: result.add texts[i + 1].color

  const poorToGood = @[paleRed, paleRed, orange, orange, softYellow, softYellow, green, green]

  test "go from red to green":
    check colorsOf(passing, "Passing", hasColors = true) == poorToGood

  test "are the other way round where less is better":
    check colorsOf(injuryProneness, "Injury proneness", hasColors = true) == poorToGood.reversed

  test "are only there if the player wants them":
    check colorsOf(passing, "Passing", hasColors = false) == repeat(gold, 8)
