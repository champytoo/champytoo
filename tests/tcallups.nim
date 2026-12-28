## The page on which a person calls up a player for a country, against the original's.

import std/options
import host/[call_up_bridge, processor]
import original_saves/game_reader
import sim/games
import countries, known_runs, pairs, states, suites
from player import computer, controlNumbers, doneControl

type Occasion = tuple[date: Date, squadSize, missing: int]

const
  buttonsOfPage = 3
  shown = 24 ## players
  occasions: array[5, Occasion] = [
    (Date(year: 1997, month: 7, day: 16), 0, 0), (Date(year: 1997, month: 8, day: 10), 14, 0),
    (Date(year: 1997, month: 8, day: 10), 25, 0), (Date(year: 1997, month: 8, day: 12), 27, 1),
    (Date(year: 1997, month: 8, day: 12), 22, 4)]

proc choose(pair: Pair; id: PlayerId; action: int) =
  ## Open the page of a player and do something there, if it is offered. The last button answers
  ## every question with yes.
  let where = "player " & $int(id) & ", " & $action
  pair.begin(callUpPageAt, {eax: int(id)}, where)
  if action in pair.port.controlNumbers:
    pair.press(action, where)
    while pair.port.controlNumbers.len < buttonsOfPage:
      pair.press(pair.port.controlNumbers[^1], where)
  check pair.press(doneControl, where).isSome

suite "calling up a player":
  for occasion in occasions:
    comparedTest $occasion:
      var pair = newPair(mainMenu, leadCountry)
      pair.ignoresAnswers = true
      pair.goTo(occasion.date)
      pair.nameSquad(occasion.squadSize, occasion.missing)
      let members = pair.port.computer.memory.readGame.listGoodOnes
      for id in members[0 ..< shown div 2] & members[^(shown div 2) .. ^1]:
        for action in [0, 1, 0, 2, 3, 2]: pair.choose(id, action)
      pair.compareEverything
