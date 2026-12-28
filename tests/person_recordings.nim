## Weeks that persons have played beside the original, recorded so that the port alone can play them
## again: what they did, and the marks of the world after each day. `tests/persons_beside.nim`
## writes them.

import std/[options, os, strutils, tables]
import host/original_fonts
import display_logs, lone_days, recordings, replay_display
import io/[comments_file, game_files, official_files, packing, stored_values]
import mode/football_year
from ui/start_menu import SlotNumber
import offices/[doors, own_match_day, own_offices, team_pages]
import sim/[bugs, name_book]
import ui/game_fonts
import world/[creation, game_store]
import world/worlds except Player
from player import newFolder

type PersonRecording* = object
  marks*: Recording
  events*: seq[Event]
  slotName*: string ## of the game that they save

const
  personFolder* = recordingFolder / "persons"
  mostShown = 12 ## of what is not the same

proc write*(recording: PersonRecording; path: string) =
  createDir(path.parentDir)
  writeFile(path, pack(toStored(recording)))

proc readPersonRecording*(path: string): PersonRecording =
  readStored(unpack(readFile(path)), result)

proc openStore*(slot: SlotNumber; name, gameFolder: string): GameStore =
  ## An empty place for saved games, but for the name of the one that is played.
  result = newGameStore(newFolder())
  result.open(openOfficial(gameFolder))
  result.slot = some(slot)
  result.name(slot, name)

proc openPages(doors: Doors; offices: OwnOffices) =
  ## Let the names lead to pages.
  let backstage {.cursor.} = offices.backstage
  doors.openSquad = proc (team: ClubId) = backstage.showTeam(team)
  doors.openPlayer = proc (player: PlayerId) = backstage.showPlayer(player, pageBugs)
  doors.openManager = proc (manager: ManagerId) = backstage.showManager(manager, pageBugs)
  doors.openReport = proc (report: MatchReport) = backstage.showReport(report)
  doors.showPhoto = proc (files: seq[string]) = discard
  doors.showOnPhoto = proc (files: seq[string]; page: ShowPage) = page()

proc shareSpellings*(world: World) =
  ## Spell family names all in one way that the original may spell in two, like `de Souza`. A
  ## report of its own is not always right about that, see `shareFamilyNames`.
  var first: Table[string, string]
  for name in world.names.names.mitems:
    if name.holder == familyNames: name.text = first.mgetOrPut(name.text.toCapitals, name.text)
  for id in world.game.players.ids:
    template name: untyped = world.game.players[id].secondName
    name = first.mgetOrPut(name.toCapitals, name)

func offerOf*(id: PlayerId; player: Player): TransferStatus =
  ## What the club of a player wants with him in a recorded game: many are for sale or can be
  ## borrowed, so that much comes of what persons try.
  if player.transferStatus != undecided or player.club.isNone: player.transferStatus
  else:
    case int(id) mod 5
    of 0: forSale
    of 1: forLoan
    else: undecided

proc offerPlayers*(world: World) =
  for id in world.game.players.ids:
    world.game.players[id].transferStatus = id.offerOf(world.game.players[id])

proc playDay(offices: OwnOffices; world: World) =
  let today = world.game.today
  while world.game.today == today: offices.playStep

proc play*(recording: PersonRecording; gameFolder: string) =
  ## Play it all again. Fails on the first day that is not the same.
  let world = create(NewWorld(leagues: recording.marks.leagues, random: recording.marks.luck,
                              readOfficial: openOfficial(gameFolder), mistakes: allMistakes))
  world.shareSpellings
  world.offerPlayers
  let log = DisplayLog(events: recording.events)
  let lettering = openGameFiles(gameFolder).readOriginalFonts.measure
  let display = newReplayDisplay(lettering, log, world)
  let doors = newDoors()
  let store = openStore(SlotNumber(1), recording.slotName, gameFolder)
  let lines = openOfficial(gameFolder)(commentaryFile).readComments
  let offices = world.newOffices(display, doors, store, lines, kept = pageBugs)
  offices.backstage.ignoresShirtClicks = true
  offices.front.hasChoices = false
  offices.matchDay.useOldSpeeds
  display.connect(offices.desk, doors)
  doors.openPages(offices)
  offices.year.goOnAfterStart(isSavedGame = false)
  var reading = recording.marks.read
  while not reading.isOver:
    let today = $world.game.today.get
    try: offices.playDay(world)
    except ValueError as problem: raise newException(ValueError, today & ": " & problem.msg)
    world.putInOrder
    let differences = reading.findDifferences(world)
    if differences.len > 0:
      raise newException(ValueError, today & ": " & $differences.len & " kinds of values differ: " &
        differences[0 ..< min(mostShown, differences.len)].join(", "))
  if not log.isOver: raise newException(ValueError, "not everything was done")
