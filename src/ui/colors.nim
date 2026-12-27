## The colors of everything but photos, by their place in the palette.
##
## From 128 on, the palette is the same on every page. After black, white and three more come groups
## of five shades of one color, each darker than the one before.

type PaletteColor* = int

const
  black*: PaletteColor = 128
  white*: PaletteColor = 129
  silver*: PaletteColor = 130
  paleRed*: PaletteColor = 133
  softRed*: PaletteColor = 134
  brightRed*: PaletteColor = 135
  red*: PaletteColor = 136
  orange*: PaletteColor = 138
  darkOrange*: PaletteColor = 139
  yellow*: PaletteColor = 143
  softYellow*: PaletteColor = 144
  gold*: PaletteColor = 145
  green*: PaletteColor = 148
  darkGreen*: PaletteColor = 152
  darkestGreen*: PaletteColor = 154
  blue*: PaletteColor = 155
  darkBlue*: PaletteColor = 156
  darkestBlue*: PaletteColor = 157
  paleGray*: PaletteColor = 163
  lightGray*: PaletteColor = 164
  gray*: PaletteColor = 165
  darkGray*: PaletteColor = 166
  paleCyan*: PaletteColor = 168
  lightCyan*: PaletteColor = 169
  cyan*: PaletteColor = 170
  darkCyan*: PaletteColor = 171
  photoBlack*: PaletteColor = 255 ## the last one of each photo

  groupSize = 5

func shade(color: PaletteColor): int =
  ## How many lighter ones there are in its group.
  (color - black) mod groupSize

func lighten*(color: PaletteColor; steps: int): PaletteColor =
  ## Up to so many shades lighter, within the group; for black it is a very dark green.
  case color
  of white, silver: color
  of black: darkestGreen
  else: color - min(steps, color.shade)

func darken*(color: PaletteColor; steps: int): PaletteColor =
  ## Up to so many shades darker, within the group; below the darkest shade there is only black.
  let darker = groupSize - 1 - color.shade
  case color
  of white, silver: silver
  of black: black
  else: (if darker == 0: black else: color + min(steps, darker))
