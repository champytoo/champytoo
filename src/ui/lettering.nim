## The sizes of letters, and how much room texts take.

import ../io/texts

type
  TextSize* = enum
    ## The game's fonts, from the smallest; the value is the number in the name of the file.
    tiny = 1, small = 2, medium = 3, large = 4, larger = 5, subtitle = 6, title = 7
  Lettering* = array[TextSize, array[char, int]]
    ## How wide each letter is.
  SizeRules = object
    rise: int ## the room above the capitals
    height: int ## of the capitals
    gap: int ## between two rows
    shadow: int ## how far that falls

const sizes: array[TextSize, SizeRules] = [
  tiny: SizeRules(rise: 2, height: 9, gap: 2, shadow: 2),
  small: SizeRules(rise: 3, height: 10, gap: 2, shadow: 2),
  medium: SizeRules(rise: 4, height: 12, gap: 2, shadow: 2),
  large: SizeRules(rise: 5, height: 14, gap: 3, shadow: 2),
  larger: SizeRules(rise: 6, height: 17, gap: 4, shadow: 2),
  subtitle: SizeRules(rise: 9, height: 17, gap: 4, shadow: 4),
  title: SizeRules(rise: 9, height: 17, gap: 4, shadow: 4)]

func width*(lettering: Lettering; text: string; size: TextSize; leastRoom = 0): int =
  ## How wide a text is, if no letter takes less than some room.
  result = 0
  for letter in text.encode: result += max(lettering[size][letter], leastRoom)

func shadow*(size: TextSize): int = sizes[size].shadow
  ## How far below and to the right of a text its shadow is.

func riseTo*(size: TextSize; y: int): int = y - sizes[size].rise
  ## Where to write so that the capitals begin at `y`.

func rowStart*(size: TextSize; y, height, row, count: int): int =
  ## Where to write one of `count` rows, counted from 0, that are centered together in a stretch.
  let rules = sizes[size]
  let needed = count * rules.height + (count - 1) * rules.gap
  y - rules.rise + (height - needed) div 2 + row * (rules.height + rules.gap)
