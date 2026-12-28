## Who sends a message that a world shows, and whether anybody has to read it, against the original.

import std/options
import app/shown_game
import host/[computer, hosted_world, messages]
import play/[doors, shown_world]
import original_saves/original_memory
import sim/lists
import ui/[display, letters]
import pairs, shown_original, states, suites
from player import close, computer, perform

proc findDifferentLetter(state: State): string =
  ## Let every team and every competition send a message.
  let player = restore(state, originalOnly)
  defer: player.close
  let world = player.computer.readWorld
  let shown = world.newShownWorld(newDoors())
  proc compare(message: Message): string =
    let (own, original) = (shown.address(message, yesOrNo),
                           player.computer.memory.address(message, yesOrNo))
    if own != original: $own & " is not " & $original else: ""
  for number in 0 ..< world.game.clubs.len:
    if result == "": result = compare(Message(team: ClubId(number), title: "Title", text: "Text"))
  for number in 0 ..< world.game.competitions.len:
    if result == "":
      result = compare(Message(competition: some(CompetitionId(number)), text: "Text"))
  if result == "": result = compare(Message(heading: "A heading", text: "Text"))

proc isUnattended(state: State; isInMenu = false): bool =
  ## Whether the game goes on by itself, which has to be the same in both.
  let player = restore(state, originalOnly)
  defer: player.close
  let own = player.computer.readWorld.newShownWorld(newDoors())
  own.isInMenu = isInMenu
  if isInMenu: player.computer.memory.write(isMenuOpenAt, 1'u8)
  let original = ShownOriginal(computer: player.computer)
  doAssert own.today == original.today
  var expected: bool
  let answer = addr expected
  player.perform(proc () = answer[] = original.isUnattended)
  result = own.isUnattended
  doAssert result == expected, $state

suite "messages of a world on the display":
  test "lets the same teams and competitions send messages":
    check findDifferentLetter(severalManagers) == ""
  test "knows whether the game goes on by itself":
    check not isUnattended(severalManagers)
    check isUnattended(unattended)
    check not isUnattended(unattended, isInMenu = true)
    check not isUnattended(mainMenu)
