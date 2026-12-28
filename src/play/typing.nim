## Let the player type a text.

import std/options
import ../sim/games
import ../ui/[display, typing]

const
  mostNameLetters* = 20 ## in the name of a person or a game
  mostFolderLetters* = 1000 ## where the original had room for 40

type TypedText = object
  text: string
  isGivenUp: bool ## with the Escape key

proc typeText(display: Display; request: TextRequest; game: Game): TypedText =
  ## Draw the text anew with each key that changes it, until it is done.
  display.show(typingPage(display.lettering, game, request))
  result.text = request.text
  var isDone = false
  while not isDone:
    let key = display.askForKey(result.text)
    case key.kind
    of accepts, givesUp:
      result.isGivenUp = key.kind == givesUp
      isDone = true
    of addsLetter, takesLetter:
      let text = result.text.press(key, request.mostLetters)
      if text != result.text:
        result.text = text
        display.change(typedText(display.lettering, text))
  display.forget(emptyField)

proc letType*(display: Display; request: TextRequest; game = Game()): string =
  ## Let the player type a text, or change one. When they press Escape it is what they had typed.
  display.typeText(request, game).text

proc askForText*(display: Display; request: TextRequest; game = Game()): Option[string] =
  ## The same, but none if they press Escape.
  let typed = display.typeText(request, game)
  if typed.isGivenUp: none(string) else: some(typed.text)
