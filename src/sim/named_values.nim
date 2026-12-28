## From one named value to another, and from a number to the value that has it.
##
## The compiler refuses `Color(number)` in all other modules (`AnyEnumConv` in `config.nims`), so
## that each place says what it does: go on to the next, take the one with a number, or draw one
## (`pick` in `random.nim`). Numbers in files are for `src/io/meanings.nim`, those of buttons for
## `src/ui/clicks.nim`.

import std/[math, options]

template withNumber(T, number: untyped): untyped =
  ## The one place where it is done, for all.
  {.push warning[AnyEnumConv]: off.}
  let value = T(number)
  {.pop.}
  value

func after*[T: enum](value: T; steps: int): T = T.withNumber(ord(value) + steps)
  ## The value that comes so many places after another one. There has to be one.

func turned*[T: enum | bool](value: T; steps: int): T =
  ## The same in a circle: the first one comes after the last. Negative steps go back.
  T.withNumber(floorMod(ord(value) + steps, ord(high(T)) + 1))

func numbered*[T: enum](values: typedesc[T]; number: int): Option[T] =
  ## The value with a number, where the first has 0. None if there are not so many.
  if number in ord(low(T)) .. ord(high(T)): some(T.withNumber(number)) else: none(T)
