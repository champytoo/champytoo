## Let the player decide how a new game is to be, or see what was decided about this one. How the
## program is to be can change in both places.

import std/setutils
import ../../sim/[games, named_values]
import ../../ui/[bars, display, game_options]
import ../../world/game_store
import sound_folder

proc change(display: Display; store: GameStore; preference: Preference) =
  ## Let a preference be the other way. Sounds need their recordings.
  let isWanted = preference notin display.preferences
  if not isWanted or preference notin {crowdSounds, spokenComments} or
      display.findSounds(store, preference):
    display.preferences[preference] = isWanted

proc ask(display: Display; store: GameStore; game: Game; choices: set[GameChoice];
         isFixed: bool): int =
  ## Show the page until the player wants something else than to change a preference.
  while true:
    display.show(gameOptionsPage(display.lettering, game, choices, display.preferences,
                                 display.matchSpeed, isFixed))
    result = display.ask
    if result < firstPreferenceTarget or result == doneTarget: return
    if result == speedTarget:
      display.matchSpeed = display.matchSpeed.next
      continue
    display.change(store, Preference.clicked(result - firstPreferenceTarget))

proc decide*(display: Display; store: GameStore): set[GameChoice] =
  ## What the player wants for new games.
  result = store.choices
  while true:
    let number = display.ask(store, Game(), result, isFixed = false)
    if number == doneTarget: return
    let choice = GameChoice.clicked(number)
    result[choice] = choice notin result

proc showChoices*(display: Display; store: GameStore; game: Game) =
  ## What was decided about a game cannot be changed any more.
  while display.ask(store, game, game.choices, isFixed = true) != doneTarget: discard
