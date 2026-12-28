## Giving out the numbers of the shirts with clicks, on the page of a team.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils]
import sim/random
import sim/teams/squads
import ui/[bars, letters, main_menu, mouse, squad, start_menu]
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

proc giveNumbers(club: var Club; numbers: Numbers) =
  ## Let only the first players in the list wear a number.
  for shirt in club.shirts.mitems: shirt.wearer = none(PlayerId)
  for place, number in numbers:
    if number.isSome: club.shirts[number.get].wearer = club.squad[place]

proc clickNumbers(before: Numbers; places: openArray[int]; button = leftButton): Numbers =
  ## The numbers of the first players in the list after somebody has clicked these places.
  let folder = newFolder()
  let numbers = new Numbers
  var places = places.toDeque
  var hasBegun = false
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words, clicker.skipsNews) = (creation.toDeque, names.toDeque, true)
    clicker.decide = proc (clicker: Clicker) =
      template club: untyped = world.game.clubs[world.findLed.get]
      if clicker.isAtMenu:
        clicker.numbers = [first].toDeque
        clicker.click(ord(squadsItem))
      elif not clicker.has(shirtTarget): clicker.click(doneTarget)
      elif not hasBegun:
        club.giveNumbers(before) # as the page has put the list in its order by now
        hasBegun = true
        clicker.click(doneTarget)
      elif places.len > 0: clicker.click(places.popFirst, button)
      else:
        numbers[] = club.readNumbers[0 ..< before.len]
        clicker.leave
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

suite "a right click on a number":
  let before = @[some(1), none(int), some(3), none(int)]

  test "takes it away from the player who has it":
    let after = @[some(1), none(int), none(int), none(int)]
    check before.clickNumbers([three], rightButton) == after

  test "gives a player without one the lowest free one of a substitute":
    let after = @[some(1), some(12), some(3), some(13)]
    check before.clickNumbers([two, four], rightButton) == after
    check before.clickNumbers([two, two], rightButton) == before

  test "does nothing if all of the substitutes are taken":
    let full = toSeq(2 .. shirtCount).mapIt(some(it)) & none(int)
    check full.clickNumbers([shirtCount - 1], rightButton) == full

  test "does nothing among all numbers":
    check before.clickNumbers([shirtTarget + 2], rightButton) == before
