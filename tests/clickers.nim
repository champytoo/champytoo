## Somebody at the window who clicks targets by their numbers, wherever they are on the page, and
## remembers what every page said.

import std/[deques, options, random, sequtils, times]
import app/[exchange, keyboard, player_input]
import ui/[approach, bars, controls, draw_commands, folder_answer, letters, main_menu, mouse]

type Clicker* = ref object of InputSource
  exchange*: Exchange
  decide*: proc (clicker: Clicker) {.gcsafe.} ## does something when there is no list any more
  watchesFast*: bool ## Does more time go by while a match is played?
  goesOn*: bool ## The game does not stop to wait, so that nothing has to be done.
  numbers*: Deque[int] ## still to be clicked
  skipsNews*: bool ## Are pages closed that come before the one with what is clicked next?
  wanders*: int ## so many clicks at random come after those
  chance: Rand
  leaves*: bool ## when all is clicked: then the window is closed
  words*: Deque[string] ## to be typed when a page asks for a text, or "" for the one that is there
  folders*: Deque[FolderAnswer] ## to be chosen in the dialog, which there is not without one
  clicked*: seq[int]
  typed*: seq[string]
  inputs: Deque[PlayerInput]
  texts*: seq[seq[string]] ## of each page on which something was clicked
  now: Duration
  glances: int ## that the game has taken since the last click

const
  (escape*, stepBack*) = (-1, -2) ## as the numbers of targets: the Escape key, and B
  moment = initDuration(milliseconds = 10)
  passage = initDuration(milliseconds = 150) ## of a match that somebody watches
  someWords = ["", "7", "Ada"]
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
  let (x, y) = control.middle
  clicker.inputs.addLast PlayerInput(kind: mouseInput,
                                     mouse: MouseState(x: x, y: y, buttons: buttons))

proc click*(clicker: Clicker; number: int; button = leftButton) =
  clicker.clicked.add number
  let control = clicker.find(number)
  for buttons in [{}, {button}, {}]: clicker.moveTo(control, buttons)

proc drag*(clicker: Clicker; number, onto: int) =
  let (picked, goal) = (clicker.find(number), clicker.find(onto))
  for buttons in [{}, {leftButton}]: clicker.moveTo(picked, buttons)
  for buttons in [{leftButton}, {}]: clicker.moveTo(goal, buttons)

proc write(clicker: Clicker; word: string) =
  ## A `\b` takes a letter away.
  for letter in word:
    let code = if letter == '\b': uint16(backspaceKey) else: uint16(letter)
    clicker.inputs.addLast PlayerInput(kind: keyInput, code: code)
  clicker.inputs.addLast PlayerInput(kind: keyInput, code: uint16(enterKey))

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
    else:
      let key = if number == escape: escapeKey else: backKey
      clicker.inputs.addLast PlayerInput(kind: keyInput, code: uint16(key))
  elif clicker.wanders > 0 and (isTyping or controls.len > 0):
    dec clicker.wanders
    if isTyping: clicker.enter(clicker.chance.sample(someWords))
    else: clicker.click(clicker.chance.sample(controls).number)
  elif controls.len == 0 and not isTyping: clicker.write("") # a photo, which any key ends
  elif clicker.numbers.len == 0 and clicker.decide != nil: clicker.decide(clicker)
  elif clicker.leaves and clicker.numbers.len == 0: clicker.leave
  else: doAssert false, "the game waits with nothing left to click: " & $clicker.texts[^1]

method time(clicker: Clicker): Duration = clicker.now

method letPass(clicker: Clicker; time: Duration) = clicker.now += time

method next(clicker: Clicker; patience: Option[Duration]): Option[PlayerInput] =
  let isWatching = clicker.goesOn and clicker.watchesFast
  clicker.now += (if isWatching: passage else: moment)
  if clicker.inputs.len == 0:
    inc clicker.glances
    if patience.isSome and clicker.glances <= mostGlances: return none(PlayerInput)
    clicker.glances = 0
    clicker.noteTexts
    clicker.goesOn = patience.isSome
    clicker.act
    if clicker.inputs.len == 0: return none(PlayerInput)
  some(clicker.inputs.popFirst)

method askForFolder(clicker: Clicker; start: string): bool =
  result = clicker.folders.len > 0
  if result:
    clicker.inputs.addLast PlayerInput(kind: folderInput, answer: clicker.folders.popFirst)
