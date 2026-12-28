## The same game twice: in the memory of the original, and as a world without it. Whatever a page
## asks and changes has to be the same in both.

import std/[algorithm, deques, options]
import host/[computer, disk, hosted_world, live_match, new_players_bridge, original_backstage,
             original_fonts]
import mode/backstage
import offices/[doors, own_backstage]
import original_saves/[game_reader, random_reader, stored_name_book]
import sim/contests except Player
import sim/games except Player
import ui/[display, game_fonts, letters, page]
import world/guests
import world/worlds except Player
import differences
from player import Player, close, computer, perform

type
  ReaderDisplay* = ref object of Display
    ## Somebody who clicks what was planned, and remembers every page.
    answers*: Deque[int]
    seen*: seq[Page]
  Both* = object
    player*: Player
    world*: World
    original*: Backstage
    own*: OwnBackstage
    doors*: Doors

  ShowPages* = proc (display: Display; backstage: Backstage) {.gcsafe.}

const allMistakes = {low(OldMistake) .. high(OldMistake)}

method show(display: ReaderDisplay; page: Page) = display.seen.add page

method change(display: ReaderDisplay; page: Page) = display.seen.add page

method ask(display: ReaderDisplay; ignored: Option[int]): int = display.answers.popFirst

method askWhereDropped(display: ReaderDisplay; ranges: DragRanges): Option[int] =
  some(display.answers.popFirst)

method isDraggable(display: ReaderDisplay; number: int): bool =
  for i in countdown(display.seen.high, 0):
    for target in display.seen[i].targets:
      if target.number == number: return target.isDraggable
  false

method address(display: ReaderDisplay; message: Message; answers: Answers): Letter =
  Letter(heading: message.heading & " " & $int(message.team), title: message.title,
         text: message.text, answers: answers)

proc readCurrentMatch(computer: Computer): CurrentMatch =
  var contest: Contest
  contest.match = computer.memory.readMatch
  computer.memory.exchangeSkills(contest, isWriting = false)
  result = CurrentMatch(match: contest.match, skills: contest.skills,
                        skilledPlaces: contest.skilledPlaces)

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

proc findDifferentPage*(both: Both; clicks: openArray[int]; show: ShowPages): string =
  ## The same with the original behind the pages: which of them is another one, or "".
  let reader = ReaderDisplay(lettering: both.own.display.lettering, answers: clicks.toDeque)
  both.perform(proc () = show(reader, both.original))
  let seen = both.read(clicks, show)
  if seen.len != reader.seen.len: return $seen.len & " pages instead of " & $reader.seen.len
  for number, page in seen:
    if $page != $reader.seen[number]:
      return "page " & $number & ": " & $page & "\nis not\n" & $reader.seen[number]
  ""

proc fillUp*(both: Both; team: ClubId) =
  ## Let guests come to a team in both games. The original has other luck afterwards, by the clock.
  both.perform(proc () = both.player.computer.fillUpTeam(team, isForMatch = false))
  both.world.fillUpTeam(team)
  both.world.random = both.player.computer.memory.readRandom

proc sendGuestsAway*(both: Both; team: ClubId) =
  both.perform(proc () = both.player.computer.sendGuestsAway(team))
  both.world.sendGuestsAway(team)

proc close*(both: Both) = both.player.close
