## How well somebody played, as a mark out of ten.

import std/strutils

func describeRating*(hundredths: int): string =
  ## With two decimals, such as `7.25`.
  $(hundredths div 100) & "." & align($(hundredths mod 100), 2, '0')
