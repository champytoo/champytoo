## How the player wants the program to be. This belongs to no game, and can change at any time.

import std/options
import ../sim/games
import ../sim/teams/lineups
import ../sim/transfers/search
from areas import Area

type
  Preference* = enum
    screenFades ## The screen goes dark and comes back when another photo is behind the next page.
    crowdSounds ## The crowd and the referee can be heard in a match.
    swappedButtons ## Those of a controller, see `ControllerLayout`.
    quietCountries ## Who leads a country does not hear of bids for the players on its shortlist.
    blackBars ## There is nothing around the picture where the screen is not 4:3.
  Commentary* = enum
    ## What somebody says about a match.
    noCommentary = "Off", originalCommentary = "Original"
    extraCommentary = "Extra" ## also what was recorded for older versions, but never used
  SkillScale* = enum
    ## The colors of a player's skills, from poor ones to good ones. Orange and yellow are between.
    noScale = "Off", redToGreen = "Red to green"
    redToCyan = "Red to cyan" ## for whoever cannot tell green from orange
  MatchSpeed* = enum
    ## How fast a match goes that somebody watches, with its comments.
    normalSpeed = "Normal", fastSpeed = "Fast (2x)", fasterSpeed = "Faster (4x)",
    fastestSpeed = "Fastest (8x)"
  TouchInput* = enum
    ## When the game follows a finger on the screen. Who holds a device with a controller can touch
    ## its screen without wanting to.
    touchWithoutController = "On without a controller", alwaysTouch = "On", neverTouch = "Off"

  FoundSounds* = object
    ## What can be heard with the recordings that there are.
    hasCrowd*: bool
    commentaries*: set[Commentary] = {noCommentary}

const speedUps*: array[MatchSpeed, int] = [1, 2, 4, 8] ## so many times as fast

func faster*(speed: MatchSpeed): MatchSpeed =
  if speed == high(MatchSpeed): speed else: succ(speed)

func slower*(speed: MatchSpeed): MatchSpeed =
  if speed == low(MatchSpeed): speed else: pred(speed)

# --- The look of a CRT ---
# The picture can look as on a monitor of 1997, if the graphics card can do that.

type
  CrtLook* = enum ## The presets.
    noLook = "Off"
    classicLook = "Classic" ## the effects as they look best to us
    customLook = "Custom" ## as the player wants them
  CrtEffect* = enum
    scanlines = "Scanlines" ## The beam draws lines, with darker gaps between them.
    phosphorDots = "Phosphor dots" ## Each color is made of red, green and blue ones.
    glow = "Glow" ## Bright things shine on what is around them.
    monitorColors = "Deeper colors" ## They are darker and stronger than today.
    highlights = "Stronger highlights" ## Colors just below the brightest are darker.
    softness = "Softness" ## Each pixel runs a little into the next one.
  EffectLevel* = enum
    noEffect = "Off", lowEffect = "Low", mediumEffect = "Medium", highEffect = "High"
  CrtEffects* = array[CrtEffect, EffectLevel]

const
  noEffects* = default(CrtEffects)
  classicEffects* = block:
    var effects = noEffects
    for level in effects.mitems: level = mediumEffect
    # More of these changes the picture a lot.
    for effect in [scanlines, phosphorDots, monitorColors, softness]: effects[effect] = lowEffect
    effects

type CrtSettings* = object
  look*: CrtLook = classicLook
  custom*: CrtEffects = classicEffects ## This stays when the player tries another look.

func effects*(settings: CrtSettings; isSoftScreen: bool): CrtEffects =
  ## What can be seen. The classic look adds no softness where the picture is soft already.
  result = case settings.look
    of noLook: noEffects
    of classicLook: classicEffects
    of customLook: settings.custom
  if isSoftScreen and settings.look == classicLook: result[softness] = noEffect

# --- Settings ---
# All that the player has decided, as it is kept in one file.

type
  WindowSettings* = object
    place*: Area ## on the desktop, in the units of the system
    fillsScreen*: bool ## until the player wants the window back
  Settings* = object
    preferences*: set[Preference]
    skillScale*: SkillScale = redToGreen
    commentary*: Commentary
    matchSpeed*: MatchSpeed ## which the player can also change during a match
    touch*: TouchInput
    crt*: CrtSettings
    photos*: string ## the name of the collection behind the pages; another one if it is not there
    comments*: string ## the same for what is written during a match
    choices*: set[GameChoice] ## for the next new game
    presets*: seq[SearchPreset] ## for the search for players, in the order of their names
    tactics*: seq[TacticsPreset] ## in the same order
    window*: Option[WindowSettings] ## none before it has been closed for the first time
