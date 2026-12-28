## What a clicked button stands for.

import std/options
import ../sim/named_values

func clicked*[T: enum](buttons: typedesc[T]; number: int; first = 0): T =
  ## The value whose button was clicked, or only pointed at, on a page with one for each. They have
  ## their numbers in order, beginning with `first`.
  T.numbered(number - first).get
