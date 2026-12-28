## Giving out the numbers of the shirts with clicks, on the page of a team.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils]
import sim/[random, squads]
import ui/[bars, letters, main_menu, squad, start_menu]
import invented_files, own_games, own_leaders, suites
from folders import newFolder

type Numbers = seq[Option[int]] ## of the players in the list, from the top

const
  (englishLeague, slot, someClub, first) = (0, 1, 1, 0) ## places in lists
  creation = [startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yesTarget,
              doneTarget]
  names = ["", "Ada", "Lovelace"]
  (one, two, three, four) = (0, 1, 2, 3) ## players in the list

func readNumbers(club: Club): Numbers = club.squadPlayers.toSeq.mapIt(club.findShirt(it))

proc clickNumbers(before: Numbers; places: openArray[int]): Numbers =
  ## The numbers of the first players in the list after somebody has clicked these places. The
  ## others wear none before that.
  let folder = newFolder()
  let numbers = new Numbers
  let places = places.toSeq
  var hasBegun = false
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words, clicker.skipsNews) = (creation.toDeque, names.toDeque, true)
    clicker.decide = proc (clicker: Clicker) =
      template club: untyped = world.game.clubs[world.findLed.get]
      if clicker.has(shirtTarget) and not hasBegun:
        hasBegun = true # the page has put the list in its order by now
        for shirt in club.shirts.mitems: shirt.wearer = none(PlayerId)
        for place, number in before:
          if number.isSome: club.shirts[number.get].wearer = club.squad[place]
        clicker.numbers = (@[doneTarget, ord(squadsItem), first] & places).toDeque
      elif clicker.has(shirtTarget):
        numbers[] = club.readNumbers[0 ..< before.len]
        clicker.leave
        return
      elif clicker.isAtMenu: clicker.numbers = [ord(squadsItem), first].toDeque
      else: clicker.numbers = [doneTarget].toDeque
      clicker.click(clicker.numbers.popFirst)
  discard folder.playWith(newAutosave(folder / "autosave"), Random(state: 1997), prepare,
                          gameFolder = inventedFolder)
  numbers[]

suite "a click on the number of a player":
  test "gives him the lowest free one if he has none":
    let before = @[some(1), none(int), some(3), none(int)]
    check before.clickNumbers([two]) == @[some(1), some(2), some(3), none(int)]
    check before.clickNumbers([four, two]) == @[some(1), some(4), some(3), some(2)]

  test "leaves him the one that he has":
    let before = @[some(5), none(int), some(3), none(int)]
    check before.clickNumbers([one, three]) == before

  test "does nothing if all are taken":
    let before = toSeq(1 .. shirtCount).mapIt(some(it)) & none(int)
    check before.clickNumbers([shirtCount]) == before
