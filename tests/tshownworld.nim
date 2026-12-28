## The port's display with a world behind it: who sends a message, what day it is, and the pages
## that open each other.

import std/[deques, options, os, sequtils, strutils]
import app/[exchange, photos, shown_game, window_display]
import host/[computer, hosted_world, messages]
import io/game_files
import play/[doors, person_doors, shown_world]
import play/teams/team_pages
import original_saves/original_memory
import sim/[clubs, lists, random, teams]
import ui/[bars, display, game_fonts, letters, squad]
import world/fixture_facts
import world/worlds except Player
import clickers, pairs, shown_original, states, suites
from play/days/everybody import newPeople
from player import Player, close, computer, gameFolder, perform

type Window = object
  world: World
  doors: Doors
  display: WindowDisplay
  clicker: Clicker

const fewPlayers = 15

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

proc openWindow(player: Player): Window =
  ## The port alone, with a game that was begun with the original.
  let world = player.computer.readWorld
  player.close
  let (files, exchange, doors) = (openGameFiles(gameFolder), newExchange(), newDoors())
  let clicker = newClicker(exchange)
  let display = newWindowDisplay(exchange, clicker, newPhotos(files, Random(state: 1997)),
                                 readGameFonts().measure, world.newShownWorld(doors))
  doors.connect(display, world.newTeamPages(display, doors))
  Window(world: world, doors: doors, display: display, clicker: clicker)

proc click(window: Window; numbers: varargs[int]) =
  ## What will be clicked, page after page.
  for number in numbers: window.clicker.numbers.addLast number

proc says(window: Window; page: int; text: string): bool =
  window.clicker.texts[page].anyIt(text.toLowerAscii in it.toLowerAscii)

func findLedTeam(world: World): ClubId =
  ## The team of the first person who plays.
  world.game.managers[world.game.humans[HumanId(0)].manager].club.get

func findSmallTeam(world: World): ClubId =
  ## A team that has too few players for its page.
  for id in world.game.clubs.ids:
    if world.game.isReal(id) and world.game.clubs[id].squadSize < fewPlayers: return id
  raise newException(ValueError, "every team has enough players")

func findReportedTeam(world: World): tuple[team: ClubId, report: int] =
  ## A team with a report of its last match.
  for id in world.game.clubs.ids:
    let last = world.findEarlierMatch(id, world.game.today.get)
    if last.isSome and last.get.report.isSome: return (id, last.get.report.get)
  raise newException(ValueError, "there are no reports")

proc photosDuringMatch(window: Window; ground: string): seq[string] =
  ## What is behind the page of a club and an old report that are looked at during a match.
  const other = "gen_4.pcx"
  let (doors, photos, seen) = (window.doors, window.display.photos, new seq[string])
  doors.playOnPhoto(@[ground], proc () =
    doors.showPhoto(@[other])
    seen[].add photos.current
    doors.showOnPhoto(@[other], proc () = seen[].add photos.current))
  seen[]

suite "a world on the display":
  test "lets the same teams and competitions send messages":
    check findDifferentLetter(severalManagers) == ""
  test "knows whether the game goes on by itself":
    check not isUnattended(severalManagers)
    check isUnattended(unattended)
    check not isUnattended(unattended, isInMenu = true)
    check not isUnattended(mainMenu)

  test "opens the page of a player from that of the team, and goes back":
    let window = openWindow(restore(severalManagers))
    let team = window.world.findLedTeam
    window.click(nameTarget, doneTarget, doneTarget)
    window.doors.openSquad(team)
    check window.clicker.numbers.len == 0
    check window.clicker.texts.len == 3
    let player = window.world.game.players[window.world.game.clubs[team].squad[0].get]
    check window.says(0, window.world.game.clubs[team].longName)
    check window.says(1, player.secondName)
    check window.says(2, window.world.game.clubs[team].longName)

  test "sends away whoever filled up a team":
    let window = openWindow(restore(severalManagers))
    let team = window.world.findSmallTeam
    let before = window.world.game.clubs[team].squadSize
    window.click(nameTarget + fewPlayers, doneTarget, doneTarget)
    window.doors.openSquad(team)
    check window.clicker.texts.len == 3 # one of them had a page
    check window.world.guests.len == 0
    check window.world.game.clubs[team].squadSize == before

  test "shows the report of an earlier match, and then the current one again":
    if not fileExists(seasonFolder / "1997-12"): skip()
    else:
      let window = openWindow(restoreFrom(seasonFolder / "1997-12"))
      let world = window.world
      ShownWorld(window.display.game).isInMenu = true # or no page would wait, as nobody plays
      let (team, last) = world.findReportedTeam
      let before = world.current
      let report = world.reports[last - 1]
      window.click(ord(lastMatchButton), doneTarget, doneTarget)
      window.doors.openSquad(team)
      for side in report.match.teams:
        check window.says(1, world.game.clubs[side.club.get].shortName)
      check window.says(1, report.names[awaySide][1].secondName)
      check world.current == before

  test "keeps the ground behind all pages until the match is over":
    let window = openWindow(restore(severalManagers))
    window.doors.showPhoto(@["gen_5.pcx"])
    check window.photosDuringMatch("gen_3.pcx") == ["gen_3.pcx", "gen_3.pcx"]
    check window.display.photos.current == "gen_5.pcx"
    window.doors.showPhoto(@["gen_4.pcx"])
    check window.display.photos.current == "gen_4.pcx"

  test "takes an application for a job":
    let window = openWindow(restore(severalManagers))
    let world = window.world
    let team = world.findLedTeam
    world.game.clubs[team].manager = none(ManagerId)
    window.doors.connect(newPeople(world, window.display))
    window.click(ord(applyButton), 1, yesTarget, doneTarget, doneTarget)
    window.doors.openSquad(team)
    check world.desks.items.mapIt(it.applications.len) == [0, 1, 0]

  test "says what the port cannot show yet":
    let window = openWindow(restore(severalManagers))
    window.click(ord(generalButton))
    expect MissingPart: window.doors.openSquad(window.world.findLedTeam)
