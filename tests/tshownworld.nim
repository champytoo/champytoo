## The port's display with a world behind it: the pages that open each other, and the photos behind
## them. `tworldmenus.nim` compares with the original who sends a message.
##
## Needs nothing of the original.

import std/[deques, options, sequtils, strutils]
import helpers/[invented_worlds, own_games, suites]
import app/[exchange, photos, shown_game, window_display]
import io/game_files
import play/[doors, shown_world, whole_game]
import play/teams/team_pages
import sim/[clubs, lists, random, teams]
import ui/[lettering, letters, names, page_parts, squad]
import world/[bookkeeping, player_facts]
from play/days/everybody import newPeople
from play/teams/squad as squad_play import listMembers

type Window = object
  world: World
  doors: Doors
  display: WindowDisplay
  clicker: Clicker

const
  fewPlayers = 15
  october = Date(year: 1997, month: 10, day: 1)

proc openWindow(world: World): Window =
  let (files, exchange, doors) = (openGameFiles(inventedFolder), newExchange(), newDoors())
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

func findReportedTeam(world: World): tuple[team: ClubId; report: int] =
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
  test "tells which names the players have typed, so that no report of a problem has them":
    let world = newSharedWorld()
    let first = world.game.managers[world.game.humans[HumanId(0)].manager].fullName
    let names = world.newShownWorld(newDoors()).typedNames
    check names.len == world.game.humans.len
    check first in names

  test "opens the page of a player from that of the team, and goes back":
    let window = openWindow(newSharedWorld())
    let team = window.world.findLedTeam
    window.click(nameTarget, doneTarget, doneTarget)
    window.doors.openSquad(team)
    check window.clicker.numbers.len == 0
    check window.clicker.texts.len == 3
    let player = window.world.listMembers(team)[0].player
    check window.says(0, window.world.game.clubs[team].longName)
    check window.says(1, player.secondName)
    check window.says(2, window.world.game.clubs[team].longName)

  test "opens no page for what only stands for a club":
    let window = openWindow(newSharedWorld())
    let game = window.display.game
    for standIn in window.world.game.standIns: check not game.openClub(standIn)
    check window.clicker.texts.len == 0
    window.click(doneTarget)
    check game.openClub(window.world.findLedTeam)
    check window.clicker.texts.len == 1

  test "sends away whoever filled up a team":
    let window = openWindow(newSharedWorld())
    let team = window.world.findSmallTeam
    let before = window.world.game.clubs[team].squadSize
    window.click(nameTarget + fewPlayers, doneTarget, doneTarget)
    window.doors.openSquad(team)
    check window.clicker.texts.len == 3 # one of them had a page
    check window.world.guests.len == 0
    check window.world.game.clubs[team].squadSize == before

  test "shows the report of an earlier match, and then the current one again":
    let window = openWindow(newWorldOn(october))
    let world = window.world
    ShownWorld(window.display.game).isInMenu = true # or no page would wait, as nobody plays
    let (team, last) = world.findReportedTeam
    let before = world.current
    let report = world.readReport(last)
    window.click(ord(lastMatchButton), doneTarget, doneTarget)
    window.doors.openSquad(team)
    for side in report.match.teams:
      check window.says(1, world.game.clubs[side.club.get].shortName)
    check window.says(1, report.names[awaySide][1].secondName)
    check world.current == before

  test "keeps the ground behind all pages until the match is over":
    let window = openWindow(newSharedWorld())
    window.doors.showPhoto(@["gen_5.pcx"])
    check window.photosDuringMatch("gen_3.pcx") == ["gen_3.pcx", "gen_3.pcx"]
    check window.display.photos.current == "gen_5.pcx"
    window.doors.showPhoto(@["gen_4.pcx"])
    check window.display.photos.current == "gen_4.pcx"

  test "takes an application for a job":
    let window = openWindow(newSharedWorld())
    let world = window.world
    let team = world.findLedTeam
    world.game.clubs[team].manager = none(ManagerId)
    window.doors.connect(newPeople(world, window.display))
    window.click(ord(applyButton), 1, yesTarget, doneTarget, doneTarget)
    window.doors.openSquad(team)
    check world.desks.items.mapIt(it.applications.len) == [0, 1, 0]

  test "says what the port cannot show yet":
    let window = openWindow(newSharedWorld())
    window.click(ord(generalButton))
    expect MissingPart: window.doors.openSquad(window.world.findLedTeam)
