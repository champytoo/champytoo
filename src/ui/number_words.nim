## Small numbers as words, as the game's messages have them.

import languages, wording

func numberWord*(number: int): string =
  ## How many there are of something, such as `no` or `two`.
  if number == 0: tr("no", context = "a number of things, such as: no goals") else: number.spell
