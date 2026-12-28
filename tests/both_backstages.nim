## The same game twice: in the memory of the original, and as a world without it. Whatever a page
## asks and changes has to be the same in both.

import std/[algorithm, deques, options]
import host/[computer, disk, hosted_world, new_players_bridge, original_backstage,
             original_fonts]
import mode/backstage
import offices/[doors, own_backstage]
import original_saves/[game_reader, random_reader, stored_name_book]
import sim/contests except Player
import sim/games except Player
import ui/[display, game_fonts, page]
import world/guests
import world/worlds except Player
import differences, reader_display
from player import Player, close, computer, perform

type
  Both* = object
    player*: Player
    world*: World
    original*: Backstage
    own*: OwnBackstage
    doors*: Doors

  ShowPages* = proc (display: Display; backstage: Backstage) {.gcsafe.}

const allMistakes = {low(OldMistake) .. high(OldMistake)}

proc readWorldWithSentences(computer: Computer; inMatch: bool): World =
  ## The world with those texts in its book of names that the original has there too, as what
  ## players are called who are made up depends on how many there are.
  result = computer.readWorld
  result.names = computer.memory.readBook.book
  result.game = computer.memory.readGame
  if inMatch: result.current = computer.readCurrentMatch

proc newBoth*(player: Player; inMatch = false): Both =
  let world = player.computer.readWorldWithSentences(inMatch)
  let doors = newDoors()
  let lettering = player.computer.disk.game.readOriginalFonts.measure
  result = Both(player: player, world: world, original: player.computer.newBackstage,
                own: world.newBackstage(ReaderDisplay(lettering: lettering), doors), doors: doors)
  result.own.mistakes = allMistakes
  result.own.overflowsDemands = true

proc forgetGuests(world: World) =
  ## Whoever was made up for an earlier match has a page only until somebody else gets his number,
  ## and it does not matter who left first. The original still takes the next one with the same
  ## number for him if the names happen to be the same.
  world.formerGuests = world.formerGuests.sortedByIt(int(it.id))
  for report in world.reports.mitems:
    for side in report.names.mitems:
      for name in side.mitems:
        if name.player.isSome and world.isGuest(name.player.get): name.player = none(PlayerId)

proc findDifference*(both: Both; inMatch = false): string =
  ## What is not the same in the two games, or "". Names at the last rating are not compared here,
  ## as they are in the reports.
  let original = both.player.computer.readWorldWithSentences(inMatch)
  original.current.names = both.world.current.names
  for world in [original, both.world]: world.forgetGuests
  findDifference(original, both.world)

proc perform*(both: Both; task: proc () {.gcsafe.}) = both.player.perform(task)
  ## Do something that calls the original's routines.

proc findDifference*[T](both: Both; question: proc (backstage: Backstage): T {.gcsafe.}): string =
  ## What is not the same in the answers of the two, or in their luck afterwards.
  var first, second: T
  let answer = addr first
  both.perform(proc () =
    answer[] = question(both.original))
  second = question(both.own)
  result = findDifference(first, second)
  if result == "":
    result = findDifference(both.player.computer.memory.readRandom, both.world.random)

proc read*(both: Both; clicks: openArray[int]; show: ShowPages): seq[Page] {.discardable.} =
  ## What somebody sees on the port's own pages who clicks this.
  let reader = ReaderDisplay(both.own.display)
  reader.answers = clicks.toDeque
  reader.seen.setLen(0)
  show(reader, both.own)
  doAssert reader.answers.len == 0, "not everything was clicked"
  reader.seen

proc fillUp*(both: Both; team: ClubId) =
  ## Let guests come to a team in both games. The original has other luck afterwards, by the clock.
  both.perform(proc () = both.player.computer.fillUpTeam(team, isForMatch = false))
  both.world.fillUpTeam(team)
  both.world.random = both.player.computer.memory.readRandom

proc sendGuestsAway*(both: Both; team: ClubId) =
  both.perform(proc () = both.player.computer.sendGuestsAway(team))
  both.world.sendGuestsAway(team)

proc close*(both: Both) = both.player.close
