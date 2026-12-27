## The colors that the teams of a match wear. If the shirts are too much alike one of them changes.

import contests

type Hue = enum
  ## The colors that shirts can have, each in five shades but for the first two.
  black, white, red, orange, yellow, green, blue, purple, gray, cyan, teal, maroon

const
  # Places in the palette.
  blackShade = 128
  whiteShades = [129, 130]
  firstShade = 133 ## of red, before those of all others
  shadesPerHue = 5
  darkestBlue = 157

  lookAlikes: array[Hue, set[Hue]] = [
    {black, purple, maroon}, {white, cyan}, {red, orange, purple, maroon}, {red, orange, yellow},
    {orange, yellow}, {green, teal}, {blue, purple, teal, maroon},
    {black, red, blue, purple, maroon}, {gray, cyan, teal}, {white, gray, cyan, teal},
    {green, blue, gray, cyan, teal}, {black, red, blue, purple, maroon}]

func hueOf(shade: int): Option[Hue] =
  let number = ord(red) + (shade - firstShade) div shadesPerHue
  if shade == blackShade: some(black)
  elif shade in whiteShades: some(white)
  elif shade >= firstShade and number <= ord(high(Hue)): some(Hue(number))
  else: none(Hue)

func areAlike(one, other: Colors): bool =
  ## Would the shirts of two teams be mistaken for each other? The darkest blue looks black.
  let hues = [one.background.hueOf, other.background.hueOf]
  if hues[0].isNone or hues[1].isNone: return false
  hues[1].get in lookAlikes[hues[0].get] or
    hues[0].get == black and other.background == darkestBlue or
    hues[1].get == black and one.background == darkestBlue

func swapped(colors: Colors): Colors = Colors(text: colors.background, background: colors.text)

func chooseColors*(contest: var Contest) =
  ## Dress both teams. In the Champions League it is the home side that changes, elsewhere the away
  ## side; if its other colors are no better it wears its colors the other way round.
  for side in MatchSide: contest.team(side).colors = contest.clubOf(side).homeColors
  let isHomeChanging =
    contest.match.competition.get == contest.game.famous[championsLeague]
  let changing = if isHomeChanging: homeSide else: awaySide
  let (usual, second) = (contest.clubOf(changing).homeColors, contest.clubOf(changing).awayColors)
  for colors in [second, usual.swapped, second.swapped]:
    if not areAlike(contest.team(homeSide).colors, contest.team(awaySide).colors): return
    contest.team(changing).colors = colors
