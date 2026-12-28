## Let the player decide how a new game is to be, or see what was decided about this one. How the
## program is to be can change in both places.

import std/setutils
import ../../sim/[games, named_values]
import ../../ui/[bars, display, game_options]

proc ask(display: Display; game: Game; choices: set[GameChoice]; isFixed: bool): int =
  ## Show the page until the player wants something else than to change a preference.
  while true:
    display.show(gameOptionsPage(display.lettering, game, choices, display.preferences,
                                 display.matchSpeed, isFixed))
    result = display.ask
    if result < firstPreferenceTarget or result == doneTarget: return
    if result == speedTarget:
      display.matchSpeed = display.matchSpeed.next
      continue
    let preference = Preference.clicked(result - firstPreferenceTarget)
    display.preferences[preference] = preference notin display.preferences

proc decide*(display: Display; before: set[GameChoice]): set[GameChoice] =
  ## What the player wants for new games.
  result = before
  while true:
    let number = display.ask(Game(), result, isFixed = false)
    if number == doneTarget: return
    let choice = GameChoice.clicked(number)
    result[choice] = choice notin result

proc showChoices*(display: Display; game: Game) =
  ## What was decided about a game cannot be changed any more.
  while display.ask(game, game.choices, isFixed = true) != doneTarget: discard
