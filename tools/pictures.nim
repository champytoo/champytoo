## Plays the game by a list of steps, without a window, and saves pictures of its pages.
##
##     tools/bin/nim c -r tools/pictures.nim FOLDER STEP...
##     tools/bin/nim c -r tools/pictures.nim work/pages "Game Options" Display picture:display
##
## The pictures get into the folder. They only have the page, as the window itself draws the
## pointer, the glow around what is selected and the CRT effects. Each step does something on the
## open page:
##
##     TEXT          click the button with this text, or the name in a list; the first of several
##     #NUMBER       click what has this number, which `list` tells
##     right:...     the same two with the right button
##     type:TEXT     type a text in place of the one that is there, and press Enter
##     key:NAME      press `enter`, `escape`, or a letter such as `m`
##     picture:NAME  save NAME.png
##     list          print what the page says, and what can be clicked; often that is enough
##     until:TEXT    press `Done`, or what is selected first, until a page says this
##
## The saved games and all that is imported are in `FOLDER/saves`, as in the folder of a player, and
## stay there for the next time. At first this has the saved game of `tests/saves/`, which `Restore
## Game` opens:
##
##     tools/bin/nim c -r tools/pictures.nim work/pages "Restore Game" "Squad Details" \
##         Leicester picture:squad list

import std/[deques, options, os, sequtils, strutils, times, unicode]
import app/[exchange, painter, photos, player_input, sdl, window_display]
import io/game_files
import play/menus/game_shelf
import play/whole_game
import sim/random
import ui/[areas, controls, draw_commands, lettering, page_parts, pictures]

type
  Words = tuple[x, y: int; text: string] ## that are on the page, and a place near their beginning
  Visitor = ref object of InputSource
    ## Who plays: the game asks them for what they do next.
    exchange: Exchange
    steps: Deque[string]
    inputs: Deque[PlayerInput] ## of the last step, that the game has not asked for yet
    now: Duration ## Time only passes when the game waits, so nobody has to wait for it.
    glances: int ## so often the game has only looked for input since the last step
    pages: int ## that were passed by the step `until`
    words: seq[Words]
    folder: string
    surface: ptr Surface
    renderer: Renderer
    painter: Painter

const
  scale = 2 ## pixels for each of the original's
  belowTop = 8 ## of a letter: within it, whatever its size
  mostGlances = 20 ## before the next step, if a page does not stop for it
  mostPages = 1000
  longestText = 200 ## to delete before another one is typed
  firstSave = currentSourcePath().parentDir.parentDir / "tests" / "saves" / "0.9.save"

# --- What is on the page ---

proc look(visitor: Visitor) =
  ## Paint what is new, and remember what the page says. Whatever is drawn over a text hides it.
  let commands = visitor.exchange.takeDrawings
  visitor.painter.paint(commands)
  for command in commands:
    case command.kind
    of pictureCommand:
      if command.isPhoto: visitor.words.setLen(0) # A page begins with its photo.
    of fillCommand: visitor.words.keepItIf(not command.box.covers(it.x, it.y))
    of textCommand: visitor.words.add (command.textX, command.textY + belowTop, command.text)
    else: discard

func join(words: seq[Words]): string =
  ## Their shadows are texts of their own, which say the same.
  words.mapIt(it.text.strip).deduplicate(isSorted = true).join(" ")

func isOn(words: Words; control: Control): bool = control.area.covers(words.x, words.y)

proc textOf(visitor: Visitor; control: Control): string =
  visitor.words.filterIt(it.isOn(control)).join

proc list(visitor: Visitor) =
  let controls = visitor.exchange.readControls
  echo visitor.words.filterIt((let words = it; not controls.anyIt(words.isOn(it)))).join
  for control in controls: echo "  #", control.number, " ", visitor.textOf(control)

proc savePicture(visitor: Visitor; name: string) =
  ensure renderTexture(visitor.renderer, visitor.painter.screen, nil, nil)
  ensure renderPresent(visitor.renderer)
  let path = visitor.folder / name & ".png"
  ensure savePNG(visitor.surface, cstring(path))
  echo path

# --- What the visitor does ---

proc fail(visitor: Visitor; problem: string) =
  echo problem, ". The page says:"
  visitor.list
  quit 1

proc press(visitor: Visitor; control: Control; button = leftButton) =
  ## Click it. On a button with arrows that is the half that goes forward.
  var (x, y) = control.middle
  if control.hasArrows: x += control.area.width div 4
  for buttons in [{}, {button}, {}]:
    visitor.inputs.addLast PlayerInput(kind: mouseInput,
                                       mouse: MouseState(x: x, y: y, buttons: buttons))

proc click(visitor: Visitor; wanted: string; button = leftButton) =
  let controls = visitor.exchange.readControls
  let isNumber = wanted.startsWith("#")
  var found = controls.filterIt((if isNumber: "#" & $it.number else: visitor.textOf(it)) == wanted)
  if found.len == 0 and not isNumber: found = controls.filterIt(wanted in visitor.textOf(it))
  if found.len == 0: visitor.fail("There is no " & wanted)
  visitor.press(found[0], button)

proc press(visitor: Visitor; key: player_input.KeyCode) =
  visitor.inputs.addLast PlayerInput(kind: keyInput, code: key)

proc write(visitor: Visitor; text: string) =
  for _ in 1 .. longestText: visitor.press(backspaceKey.code)
  for letter in text.runes: visitor.press(letter.code)
  visitor.press(enterKey.code)

proc pressKey(visitor: Visitor; name: string) =
  case name
  of "enter": visitor.press(enterKey.code)
  of "escape": visitor.press(escapeKey.code)
  else: visitor.press(name.runeAt(0).code)

proc goOn(visitor: Visitor; text: string) =
  ## Leave the page, unless it says this.
  if text in visitor.words.join:
    visitor.pages = 0
    return
  visitor.steps.addFirst "until:" & text
  inc visitor.pages
  if visitor.pages > mostPages: visitor.fail("No page says " & text)
  let page = visitor.exchange.readPage
  for number in [some(doneTarget), page.opening.start]:
    for control in page.controls:
      if some(control.number) == number:
        visitor.press(control)
        return

proc act(visitor: Visitor) =
  ## Do the next step, or leave the game after the last one.
  visitor.look
  if visitor.steps.len == 0:
    visitor.inputs.addLast PlayerInput(kind: leaveInput)
    return
  let step = visitor.steps.popFirst
  let (kind, rest) = (step.split(':')[0], step.split(':', maxsplit = 1)[^1])
  case kind
  of "right": visitor.click(rest, rightButton)
  of "type": visitor.write(rest)
  of "key": visitor.pressKey(rest)
  of "picture": visitor.savePicture(rest)
  of "list": visitor.list
  of "until": visitor.goOn(rest)
  else: visitor.click(step)

method time(visitor: Visitor): Duration = visitor.now

method letPass(visitor: Visitor; time: Duration) = visitor.now += time

method next(visitor: Visitor; patience: Option[Duration]): Option[PlayerInput] =
  ## If the game has little patience, it only looks for input in between, such as during a match.
  if visitor.inputs.len == 0 and patience.isSome:
    visitor.now += patience.get
    inc visitor.glances
    if patience.get == DurationZero or visitor.glances < mostGlances: return none(PlayerInput)
    visitor.act
  while visitor.inputs.len == 0 and patience.isNone: visitor.act
  visitor.glances = 0
  if visitor.inputs.len > 0: some(visitor.inputs.popFirst) else: none(PlayerInput)

# --- Beginning ---

proc newVisitor(folder: string; steps: openArray[string]): Visitor =
  result = Visitor(exchange: newExchange(), steps: steps.toDeque, folder: folder)
  result.surface = createSurface(scale * pictureWidth, scale * pictureHeight, PIXELFORMAT_XRGB8888)
  ensure result.surface != nil
  result.renderer = createSoftwareRenderer(result.surface)
  ensure result.renderer != nil
  result.painter = newPainter(result.renderer, readGameFonts(), scale)

proc main(folder: string; steps: openArray[string]) =
  let (saves, autosave) = (folder / "saves", folder / "autosave")
  removeFile(autosave) # of the last time, which would be one more game to choose from
  if not dirExists(saves):
    createDir(saves)
    copyFile(firstSave, saves / "game-1.save")
  let visitor = newVisitor(folder, steps)
  let luck = Random(state: 1997) # so that the same steps lead to the same pages
  let display = newWindowDisplay(visitor.exchange, visitor, newPhotos(openGameFiles(""), luck),
                                 readGameFonts().measure)
  try: display.newWholeGame(saves, luck, newAutosave(autosave)).play
  except PlayerLeft: discard

if paramCount() < 2: quit "tools/pictures.nim FOLDER STEP..., see its first lines"
main(paramStr(1), commandLineParams()[1 .. ^1])
