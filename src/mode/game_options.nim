## Let the player decide how a new game is to be, or see what was decided about this one.

import std/setutils
import ../sim/[games, named_values]
import ../ui/[bars, display, game_options]

proc decide*(display: Display; before: set[GameChoice]): set[GameChoice] =
  ## What the player wants for new games.
  result = before
  while true:
    display.show(gameOptionsPage(display.lettering, Game(), result, isFixed = false))
    let number = display.ask
    if number == doneTarget: return
    let choice = GameChoice.clicked(number)
    result[choice] = choice notin result

proc showChoices*(display: Display; game: Game) =
  ## They cannot be changed any more.
  display.show(gameOptionsPage(display.lettering, game, game.choices, isFixed = true))
  while display.ask != doneTarget: discard
