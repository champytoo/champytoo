## Typing a text on the port's page against the original's.

import std/options
import app/player_input
import host/[computer, input, layout, processor, typing_bridge]
import original_saves/original_memory
import ui/display
import pairs, player, states, suites

const
  places = [messagePlace, messagePlace + 0x100, messagePlace + 0x200]
  request = TextRequest(title: "A Title", prompt: "Please enter something", mostLetters: 8,
                        text: "Goal")

proc open(player: Player) =
  let answer = new Option[int32]
  player.answer = answer
  player.perform(proc () = answer[] = some(player.computer.call(typingAt,
    {eax: int(places[0]), edx: int(places[1]), ebx: request.mostLetters, ecx: 0},
    int(places[2]))))

proc openTyping(state: State): Pair =
  ## Both with the page open.
  result = newPair(state, proc (memory: OriginalMemory) =
    for i, text in [request.title, request.prompt, request.text]:
      memory.writeBytes(places[i], text & "\0"))
  result.ignoresAnswers = true # the places of the texts
  result.act("the page", open)

proc press(pair: Pair; key: uint16): Answer {.discardable.} =
  pair.act("key " & $key, proc (player: Player) =
    player.computer.input.pressKey(key)
    player.wait)

proc press(pair: Pair; key: SpecialKey): Answer {.discardable.} = pair.press(key.toBios)

proc press(pair: Pair; letters: string) =
  for letter in letters: pair.press(uint16(letter))

proc readText(player: Player): string =
  ## What a page has returned.
  player.computer.memory.readText(cast[Address](player.answer[].get))

proc check(pair: Pair; text: string) =
  ## Both have returned this text.
  for player in [pair.original, pair.port]: check player.readText == text
  pair.compareEverything

suite "typing":
  test "changes a text that is there":
    let pair = openTyping(mainMenu)
    pair.press("s A~!x")
    for _ in 1 .. 2: pair.press(backspaceKey)
    pair.press("345")
    require pair.press(enterKey).isSome
    pair.check("Goals 34")

  test "can empty a text and give it up":
    let pair = openTyping(created)
    for _ in 1 .. 6: pair.press(backspaceKey)
    pair.press("MWWWW")
    require pair.press(escapeKey).isSome
    pair.check("MWWWW")

  test "goes on while the mouse moves over the text":
    let pair = openTyping(mainMenu)
    for (x, y) in [(320, 245), (300, 240), (5, 5), (639, 479), (330, 250)]:
      pair.act("the mouse at " & $x, proc (player: Player) =
        player.moveMouse(MouseState(x: x, y: y))
        player.wait)
      pair.press("a")
    pair.act("a click", proc (player: Player) = player.click(320, 250, rightButton))
    require pair.press(enterKey).isSome
    pair.check("Goalaaaa")
