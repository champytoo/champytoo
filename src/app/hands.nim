## What the player does with mouse and keys, taken one step after the other.
##
## So a click that comes while the game computes is not lost, and each press is seen before its
## release.

import std/[deques, options, times]
import ../ui/[areas, folder_answer, mouse]
import player_input

type
  PlayerLeft* = object of CatchableError
    ## Raised where the game waits when the player has closed the window, and at each later wait.
  Hands* = object
    source: InputSource
    mouse*: MouseState ## as it was at the last step
    held*: set[MouseButton] ## and have not done yet what they were pressed for
    pressedLast*: MouseButton
    moves: Deque[MouseState] ## the steps to come
    keys: Deque[uint16]
    answer: Option[FolderAnswer]
    hasLeft: bool

const
  firstRepeat* = initDuration(milliseconds = 400) ## that a button is held before it counts again
  nextRepeat* = initDuration(milliseconds = 80)

func newHands*(source: InputSource): Hands = Hands(source: source, mouse: restingMouse())

proc time*(hands: Hands): Duration = hands.source.time

proc letPassUntil*(hands: Hands; ending: Duration) =
  ## Go on at some time, whatever the player does until then.
  if ending > hands.time: hands.source.letPass(ending - hands.time)

func hasMoved*(hands: Hands): bool = hands.moves.len > 0
  ## Is there a step of the mouse to come?

func isIdle*(hands: Hands): bool = hands.moves.len == 0 and hands.keys.len == 0
  ## Is there nothing at all to come?

proc remember(hands: var Hands; input: PlayerInput) =
  case input.kind
  of mouseInput: hands.moves.addLast input.mouse
  of keyInput: hands.keys.addLast input.code
  of leaveInput: hands.hasLeft = true
  of folderInput: hands.answer = some(input.answer)

proc gather(hands: var Hands) =
  ## Take all that is there already. When the player has left, nothing goes on here.
  while (let input = hands.source.next(some(DurationZero)); input.isSome): hands.remember(input.get)
  if hands.hasLeft: raise newException(PlayerLeft, "the player has closed the window")

proc wait*(hands: var Hands; patience: Option[Duration]) =
  ## Wait until the player does something, or until the end of the patience.
  let input = hands.source.next(if hands.hasLeft: some(DurationZero) else: patience)
  if input.isSome: hands.remember(input.get)
  hands.gather

proc takeKey*(hands: var Hands): Option[uint16] =
  ## The next key, if one was pressed.
  hands.gather
  if hands.keys.len > 0: some(hands.keys.popFirst) else: none(uint16)

proc takeCharacter*(hands: var Hands): Option[char] =
  ## The same key, as a character.
  hands.takeKey.map(func (key: uint16): char = char(key and 0xFF))

proc findKeyWithin*(hands: var Hands; time: Duration): tuple[key: Option[char], passed: Duration] =
  ## Wait for a key, but no longer than some time.
  let began = hands.time
  while true:
    result = (hands.takeCharacter, hands.time - began)
    if result.key.isSome or result.passed >= time: return
    hands.wait(some(time - result.passed))

func moveOn*(hands: var Hands) =
  ## Take the next step of the mouse, if there is one. Of several mere moves only the last counts,
  ## but a button counts where it went down.
  if hands.moves.len == 0: return
  var next = hands.moves.popFirst
  while next.buttons == hands.mouse.buttons and hands.moves.len > 0 and
      hands.moves.peekFirst.buttons == next.buttons:
    next = hands.moves.popFirst
  let pressed = next.buttons - hands.mouse.buttons
  hands.held = hands.held * next.buttons + pressed
  for button in pressed: hands.pressedLast = button
  hands.mouse = next

proc areHolding*(hands: var Hands; area: Area; time: Duration): bool =
  ## Do they still hold a button after some time, without having left an area?
  let ending = hands.time + time
  while hands.held != {} and area.covers(hands.mouse.x, hands.mouse.y):
    let rest = ending - hands.time
    if rest <= DurationZero: return true
    if not hands.hasMoved: hands.wait(some(rest))
    hands.moveOn
  false

func letGo*(hands: var Hands) = hands.held = {}
  ## What is held has done what it was pressed for.

proc askForFolder*(hands: var Hands; start: string): bool =
  ## Ask the player for a folder. False if that is not possible here.
  hands.answer = none(FolderAnswer)
  hands.source.askForFolder(start)

proc takeAnswer*(hands: var Hands): Option[FolderAnswer] =
  ## Their answer, if it is there. Whatever else they do meanwhile is not meant for the game.
  hands.gather
  hands.moves.clear
  hands.keys.clear
  hands.answer
