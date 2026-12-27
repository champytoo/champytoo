## What the original writes down in the careers of managers.

import ../sim/lists
import computer, fraction_calls

type CareerEvent* = enum
  tookOver = 0, resigned = 1, managerOfMonth = 13, managerOfYear = 14, pointsOfSeason = 15

const noteInCareerAt = 0x4EEC8'u32

proc noteInCareer*(computer: Computer; team: ClubId; event: CareerEvent; facts: varargs[float]) =
  ## Add something to the career of the manager of a team, if it has one, and numbers about it.
  var arguments = @[int(team), ord(event)]
  for fact in facts: arguments.add fact.halves
  computer.call(noteInCareerAt, noRegisters, arguments)
