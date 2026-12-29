## How the player wants the program to be. This belongs to no game, and can change at any time.

type
  Preference* = enum
    screenFades ## The screen goes dark and comes back when another photo is behind the next page.
    skillColors ## The skills of a player are red, orange, yellow or green, from poor to good.
    crowdSounds ## The crowd and the referee can be heard in a match.
    spokenComments ## Somebody comments on it.
    crtLook ## The picture looks as on a monitor of 1997, if the graphics card can do that.
  MatchSpeed* = enum
    ## How fast a match goes that somebody watches, with its comments.
    normalSpeed = "Normal", threefoldSpeed = "3x", sixfoldSpeed = "6x", twelvefoldSpeed = "12x"

const
  usualPreferences* = {crtLook} ## as long as the player has not chosen others
  speedUps*: array[MatchSpeed, int] = [1, 3, 6, 12] ## so many times as fast

func next*(speed: MatchSpeed): MatchSpeed =
  ## The next one up. After the fastest comes the first again.
  if speed == high(MatchSpeed): low(MatchSpeed) else: succ(speed)
