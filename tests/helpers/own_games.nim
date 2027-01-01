## Playing a whole game of ChampyToo alone, by a list of clicks or by leading a team.

import std/[deques, options, os, random, sequtils, strutils, times]
import app/[exchange, photos, player_input, window_display]
import io/game_files
import play/whole_game
import play/matches/[match_host, match_show]
from play/teams/squad as squad_page import listMembers
import sim/[bugs, clubs, random]
import sim/matches/[match_plans, team_sheets]
import sim/teams/[availability, squads]
import ui/[bids, controls, draw_commands, lettering, match_incidents, menus, messages, page_parts,
           squad, tactics]
import world/[game_store, match_traces]
import ui/menus as front_menu
import sim/teams except Place
import world/worlds except Exchange
import sim/matches/contests except Place
from folders import bringGame, gameFolder

export bugs, game_store, newAutosave, worlds

# --- Clickers ---
# Somebody at the window who clicks targets by their numbers, wherever they are on the page, and
# remembers what every page said.

type Clicker* = ref object of InputSource
  exchange*: Exchange
  decide*: proc (clicker: Clicker) {.gcsafe.} ## does something when there is no list any more
  atGlance*: proc (clicker: Clicker) {.gcsafe.}
    ## does something each time that the game looks for it, even if it does not wait
  watchesFast*: bool ## Does more time go by while a match is played?
  goesOn*: bool ## The game does not stop to wait, so that nothing has to be done.
  numbers*: Deque[int] ## still to be clicked
  skipsNews*: bool ## Are pages closed that come before the one with what is clicked next?
  wanders*: int ## so many clicks at random come after those
  chance: Rand
  leaves*: bool ## when all is clicked: then the window is closed
  words*: Deque[string] ## to be typed when a page asks for a text, or "" for the one that is there
  clicked*: seq[int]
  typed*: seq[string]
  inputs: Deque[PlayerInput]
  texts*: seq[seq[string]] ## of each page on which something was clicked
  now: Duration
  glances: int ## that the game has taken since the last click

const
  (escape*, stepBack*, star*) = (-1, -2, -3)
    ## as the numbers of targets: the Escape key, B, and what quits
  moment = initDuration(milliseconds = 10)
  passage = initDuration(milliseconds = 150) ## of a match that somebody watches
  someWords = ["", "7", "Ada"]
  newGameClicks* = [startTargets[newGameItem], 0, doneTarget, 1, 1, yesTarget, doneTarget]
    ## The way to a new game with the leagues of England, in slot 1, for a person with some club.
  saveAndQuit* = [ord(optionsItem), ord(saveItem), yesTarget, doneTarget]
    ## The way from the main menu out of the program, past the first menu.
  newGameNames* = ["", "Ada", "Lovelace"] ## what is typed on that way: the slot's, and the person's
  mostGlances = 20 ## before the next click, on a page that does not stop to wait for it

func newClicker*(exchange: Exchange; seed = 1): Clicker =
  Clicker(exchange: exchange, chance: initRand(seed))

proc noteTexts*(clicker: Clicker) =
  ## Remember what was written since the last time.
  let commands = clicker.exchange.takeDrawings
  clicker.texts.add commands.filterIt(it.kind == textCommand).mapIt(it.text)

proc find(clicker: Clicker; number: int): Control =
  let found = clicker.exchange.readControls.filterIt(it.number == number)
  doAssert found.len > 0, "nothing with the number " & $number & " on " & $clicker.texts[^1]
  found[0]

func has*(clicker: Clicker; number: int): bool =
  ## Can this be clicked now?
  clicker.exchange.readControls.anyIt(it.number == number)

proc moveTo(clicker: Clicker; control: Control; buttons: set[MouseButton]) =
  ## On a button with arrows that is the half that goes forward.
  var (x, y) = control.middle
  if control.hasArrows: x += control.width div 4
  clicker.inputs.addLast PlayerInput(kind: mouseInput,
                                     mouse: MouseState(x: x, y: y, buttons: buttons))

proc click*(clicker: Clicker; number: int; button = leftButton) =
  clicker.clicked.add number
  let control = clicker.find(number)
  for buttons in [{}, {button}, {}]: clicker.moveTo(control, buttons)

proc pickUp*(clicker: Clicker; number: int) =
  ## Take hold of something, and do not let go yet.
  for buttons in [{}, {leftButton}]: clicker.moveTo(clicker.find(number), buttons)

proc drag*(clicker: Clicker; number, onto: int) =
  let (picked, goal) = (clicker.find(number), clicker.find(onto))
  for buttons in [{}, {leftButton}]: clicker.moveTo(picked, buttons)
  for buttons in [{leftButton}, {}]: clicker.moveTo(goal, buttons)

proc write(clicker: Clicker; word: string) =
  ## A `\b` takes a letter away, and an `\e` at the end gives up.
  for letter in word:
    let code = case letter
               of '\b': backspaceKey.code
               of '\e': escapeKey.code
               else: letter.code
    clicker.inputs.addLast PlayerInput(kind: keyInput, code: code)
  if not word.endsWith('\e'):
    clicker.inputs.addLast PlayerInput(kind: keyInput, code: enterKey.code)

proc enter*(clicker: Clicker; word: string) =
  ## Type an answer to a question.
  clicker.typed.add word
  clicker.glances = -word.len # the game takes one for each letter
  clicker.write(word)

proc press*(clicker: Clicker) = clicker.write("")
  ## Press a key that means nothing special.

proc leave*(clicker: Clicker) = clicker.inputs.addLast PlayerInput(kind: leaveInput)
  ## Close the window.

func skipNews(clicker: Clicker; next: int): Option[int] =
  ## What closes a page that was not reckoned with, and comes before the next click. How many there
  ## are is a matter of chance. Some ask a question, and get a no. Offers for a player are refused.
  result = none(int)
  if not clicker.skipsNews or next < 0 or clicker.has(next): return
  let isInMenu = clicker.has(ord(optionsItem)) # which has the same numbers as the others
  for target in [doneTarget, refuseTarget, noTarget]:
    if clicker.has(target) and not (isInMenu and target == refuseTarget): return some(target)

proc act(clicker: Clicker) =
  ## Do the next thing.
  let isTyping = clicker.exchange.readTyping.isTyping
  let controls = clicker.exchange.readControls
  if isTyping and clicker.words.len > 0: clicker.enter(clicker.words.popFirst)
  elif clicker.numbers.len > 0 and controls.len > 0:
    let news = clicker.skipNews(clicker.numbers.peekFirst)
    let number = if news.isSome: news.get else: clicker.numbers.popFirst
    if number >= 0: clicker.click(number)
    elif number == star: clicker.inputs.addLast PlayerInput(kind: quitInput)
    else:
      let key = if number == escape: escapeKey else: backKey
      clicker.inputs.addLast PlayerInput(kind: keyInput, code: key.code)
  elif clicker.wanders > 0 and (isTyping or controls.len > 0):
    dec clicker.wanders
    if isTyping: clicker.enter(clicker.chance.sample(someWords))
    else: clicker.click(clicker.chance.sample(controls).number)
  elif controls.len == 0 and not isTyping and (not clicker.goesOn or clicker.decide == nil):
    clicker.write("") # a photo, which any key ends
  elif clicker.numbers.len == 0 and clicker.decide != nil: clicker.decide(clicker)
  elif clicker.leaves and clicker.numbers.len == 0: clicker.leave
  else: doAssert false, "the game waits with nothing left to click: " & $clicker.texts[^1]

method time(clicker: Clicker): Duration = clicker.now

method letPass(clicker: Clicker; time: Duration) = clicker.now += time

method next(clicker: Clicker; patience: Option[Duration]): Option[PlayerInput] =
  let isWatching = clicker.goesOn and clicker.watchesFast
  clicker.now += (if isWatching: passage else: moment)
  if clicker.atGlance != nil: clicker.atGlance(clicker)
  if clicker.inputs.len == 0:
    inc clicker.glances
    if patience.isSome and clicker.glances <= mostGlances: return none(PlayerInput)
    clicker.glances = 0
    clicker.noteTexts
    clicker.goesOn = patience.isSome
    clicker.act
    if clicker.inputs.len == 0: return none(PlayerInput)
  some(clicker.inputs.popFirst)

# --- Own games ---
# Playing a whole game of ChampyToo alone, by a list of clicks.

type Played* = object
  ## What was seen of a game, and what became of it.
  clicker*: Clicker
  world*: World
  display*: WindowDisplay
  wasClosed*: bool ## The program did not end by itself.

proc newWindow(exchange: exchange.Exchange; clicker: Clicker; luck: Random;
               files: GameFiles): WindowDisplay =
  ## A window for somebody who clicks, which nobody can see.
  newWindowDisplay(exchange, clicker, newPhotos(files, luck), readGameFonts().measure)

proc playWith*(folder: string; autosave: Autosave; luck: Random;
               prepare: proc (clicker: Clicker; world: World); kept: set[Bug] = {};
               gameFolder = gameFolder): Played =
  ## Let somebody play who was prepared for it, until they close the window or the program ends.
  ## They have imported the game in the `gameFolder`, or "" if they have not imported any.
  folder.bringGame(gameFolder)
  let exchange = newExchange()
  let clicker = newClicker(exchange)
  let display = newWindow(exchange, clicker, luck, openGameFiles(""))
  let game = display.newWholeGame(folder, luck, autosave, kept)
  result = Played(clicker: clicker, world: game.world, display: display)
  prepare(clicker, game.world)
  try: game.play
  except PlayerLeft: result.wasClosed = true

proc playUntilClosed*(folder: string; autosave: Autosave; words: openArray[string];
                      clicks: openArray[int]; wanders = 0; leaves = true; skipsNews = false;
                      gameFolder = gameFolder): Played =
  ## Type and click all this, and so many things at random, and then close the window.
  let (words, clicks) = (words.toDeque, clicks.toDeque)
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (clicks, words)
    (clicker.wanders, clicker.leaves, clicker.skipsNews) = (wanders, leaves, skipsNews)
  result = folder.playWith(autosave, Random(state: 1997), prepare, gameFolder = gameFolder)
  doAssert result.clicker.numbers.len == 0, "the program ended too soon"

proc play*(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  ## Type and click all this from the first menu on, until the program ends. Returns what was seen.
  ## News that comes before the next thing to click is only read.
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks,
                         leaves = false, skipsNews = true).clicker

proc putGame*(folder: string; world: World; slot: SlotNumber; gameFolder = gameFolder) =
  ## Let a game be the only saved one. It was saved last when it says so itself.
  folder.bringGame(gameFolder)
  let store = newGameStore(folder)
  store.open
  store.keepOther(slot, "From the original", world)

func findPages*(clicker: Clicker; text: string): seq[int] =
  ## Which pages said this. The words of a letter are drawn one by one.
  result = @[]
  for number, texts in clicker.texts:
    if text in texts.deduplicate(isSorted = true).join(" "): result.add number

func saveOf*(folder: string; slot: SlotNumber): string = folder / "game-" & $slot & ".save"

# --- Able players ---
# Who can play in the match that a world is about to hold.

proc listAble*(world: World; team: ClubId): seq[PlayerId] =
  ## All of a team who can play now, but not more foreigners than are allowed.
  result = @[]
  world.withContest(world.newWorldStage(MatchShow()), {}, contest):
    let side = contest.match.findSide(team).get
    var foreigners = contest.game.competitions[contest.match.competition.get].foreigners
    for id in contest.game.clubs[team].squadPlayers:
      if contest.findObstacle(side, id).isSome: continue
      if contest.game.isForeigner(contest.game.players[id], team):
        dec foreigners
        if foreigners < 0: continue
      result.add id

# --- Own leaders ---
# Somebody at the window who leads a team of ChampyToo's own game: goes on from day to day, names
# the team, and watches its matches and stops them now and then.

from sim/random as luck import nil

type Leader* = ref object
  stops: int ## in this match
  hasLooked: bool ## at the ratings, since the match was stopped

const
  usualShirts = 16
  refuseTarget = 5 ## of an offer for a player
  stopTimes = [(firstHalf, 17), (secondHalf, 66)]
  (leaves, comes) = (9, 13) ## shirts

func ownMatches*(world: World; team: ClubId): int =
  ## How many matches of a team have a report.
  world.reports.countIt(it.match.findSide(team).isSome)

func findLed*(world: World): Option[ClubId] =
  ## The team that a person leads, if there is one. They may change it.
  for id, club in world.game.clubs:
    if world.game.isLedByHuman(id): return some(id)
  none(ClubId)

func isAtMenu*(clicker: Clicker): bool =
  ## Is the main menu open? It has the controls of its items and no others.
  let numbers = clicker.exchange.readControls.mapIt(it.number)
  numbers.len == ord(high(MainItem)) + 1 and toSeq(MainItem).allIt(ord(it) in numbers)

func isWatching(clicker: Clicker): bool = clicker.goesOn and not clicker.has(doneTarget)
  ## Is a match going on? Its reports do not stop either, but can be left.

func listNamed(club: Club): seq[PlayerId] =
  result = @[]
  for shirt in 1 .. usualShirts:
    if club.shirts[shirt].wearer.isSome: result.add club.shirts[shirt].wearer.get

proc nameTeam(clicker: Clicker; world: World; team: ClubId): bool =
  ## Give each shirt to the next one in the list who can play, unless that is so already.
  let able = world.listAble(team)
  let count = min(able.len, usualShirts)
  if world.game.clubs[team].listNamed == able[0 ..< count]: return false
  let members = world.listMembers(team).mapIt(it.id)
  for shirt in 0 ..< count:
    clicker.drag(squad.shirtTarget + shirt, squad.shirtBoxTarget + members.find(able[shirt]))
  true

proc changeTeam(clicker: Clicker; world: World; side: MatchSide): bool =
  ## Bring on a substitute if nobody was replaced yet. That is not possible if one of the two is not
  ## there any more.
  template ours: untyped = world.current.match.teams[side]
  if ours.substitutions > 0 or ours.sortOut(leaves, comes).isNone: return false
  if clicker.has(formationTarget):
    clicker.drag(tactics.shirtTarget + leaves - 1, tactics.shirtTarget + comes - 1)
  elif clicker.has(tacticsTargets[side]): clicker.click(tacticsTargets[side])
  else: return false
  true

proc watch(leader: Leader; clicker: Clicker; match: Match) =
  ## Stop a match that goes on when it is time for it.
  if match.minute == 0: leader.stops = 0
  leader.hasLooked = false
  if leader.stops < stopTimes.len and (match.period, match.minute) >= stopTimes[leader.stops]:
    inc leader.stops
    clicker.press

proc playMatch(leader: Leader; clicker: Clicker; world: World; team: ClubId): bool =
  ## Do what a match of the team needs. Returns false if that is nothing special.
  let side = world.current.match.findSide(team)
  if side.isNone: return false
  let isTeamPage = world.current.match.minute == 0 and
    clicker.has(squad.shirtTarget + usualShirts - 1)
  if isTeamPage: return clicker.nameTeam(world, team)
  let isStopped = clicker.has(ord(ratingsView)) and clicker.has(doneTarget)
  if isStopped and not leader.hasLooked:
    leader.hasLooked = true
    clicker.click(ord(ratingsView))
    return true
  world.current.match.period == secondHalf and clicker.changeTeam(world, side.get)

proc lead*(leader: Leader; clicker: Clicker; world: World) =
  ## Do what any page asks for: name the team before each match, stop it twice, look at the ratings,
  ## change somebody in the second half, and sell nobody.
  if clicker.isWatching:
    leader.watch(clicker, world.current.match)
    return
  let team = world.findLed
  if team.isSome and leader.playMatch(clicker, world, team.get): return
  if clicker.has(doneTarget): clicker.click(doneTarget)
  elif clicker.has(ord(optionsItem)): clicker.click(ord(goOnItem))
  elif clicker.has(refuseTarget): clicker.click(refuseTarget)
  else: clicker.click(yesTarget)

proc playLeading*(folder: string; words: openArray[string]; clicks: openArray[int];
                  isDone: proc (clicker: Clicker; world: World): bool {.gcsafe.};
                  visits: seq[int] = @[]; gameFolder = gameFolder): Played =
  ## Do these clicks from the first menu on, then lead the team of the only person until this is so,
  ## and close the window. The `visits` are clicks for when the main menu is open the first time.
  let (words, clicks, leader) = (words.toDeque, clicks.toDeque, Leader())
  let autosave = newAutosave(folder / "autosave")
  let left = new seq[int]
  left[] = visits
  proc prepare(clicker: Clicker; world: World) =
    (clicker.words, clicker.numbers, clicker.watchesFast) = (words, clicks, true)
    clicker.decide = proc (clicker: Clicker) =
      if left[].len > 0 and clicker.isAtMenu:
        clicker.numbers = left[].toDeque
        left[].setLen(0)
        clicker.click(clicker.numbers.popFirst)
      elif not clicker.isWatching and isDone(clicker, world): clicker.leave
      else: leader.lead(clicker, world)
  folder.playWith(autosave, luck.Random(state: 1997), prepare, gameFolder = gameFolder)
