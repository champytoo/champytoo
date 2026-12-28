## A world in another year than it was played to.

import std/options
import sim/name_book
import world/worlds

const noYear = 1900

func move[T](value: var T; name: string; years: int) =
  ## Change every year in a value. They are in fields that are called so, and in those with the
  ## season that began in that year. 1900 and those before it stand for no year.
  when T is int:
    if name in ["year", "season", "firstSeason"] and value > noYear:
      value += years
  elif T is Option:
    if value.isSome: value.get.move(name, years)
  elif T is seq | array:
    for item in value.mitems: item.move(name, years)
  elif T is object | tuple and not (T is NameBook):
    for part, field in fieldPairs(value): field.move(part, years)

func moveBy*(world: World; years: int) =
  ## Let everything have happened so many years later. What the calendar has next stays the same if
  ## that is a multiple of four, apart from the days of the week.
  let notes = world.managerNotes # They have the number of the season in place of its year.
  world[].move("", years)
  for id, own in world.managerNotes.items.mpairs:
    for number, note in own.mpairs: note.season = notes.items[id][number].season
  world.game.weekday = world.game.today.get.weekday
