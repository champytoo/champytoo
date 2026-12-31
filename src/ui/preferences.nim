## How the player wants the program to be. This belongs to no game, and can change at any time.

import std/options
import ../sim/games
from areas import Area

type
  Preference* = enum
    screenFades ## The screen goes dark and comes back when another photo is behind the next page.
    skillColors ## The skills of a player have the colors of a `SkillScale`.
    crowdSounds ## The crowd and the referee can be heard in a match.
    spokenComments ## Somebody comments on it.
    extraComments ## They also say what was recorded for older versions, but never used.
    swappedButtons ## Those of a controller, see `ControllerLayout`.
    cyanSkills ## Good skills are cyan, for whoever cannot tell green from orange.
  SkillScale* = enum
    ## From poor skills to good ones, with orange and yellow in between.
    noScale = "Off", redToGreen = "Red to green", redToCyan = "Red to cyan"
  MatchSpeed* = enum
    ## How fast a match goes that somebody watches, with its comments.
    normalSpeed = "Normal", fastSpeed = "Fast (2x)", fasterSpeed = "Faster (4x)",
    fastestSpeed = "Fastest (8x)"

  TouchInput* = enum
    ## When the game follows a finger on the screen. Who holds a device with a controller can touch
    ## its screen without wanting to.
    touchWithoutController = "On without a controller", alwaysTouch = "On", neverTouch = "Off"

const
  soundPreferences* = {crowdSounds, spokenComments} ## They need the files of an older version.
  speedUps*: array[MatchSpeed, int] = [1, 2, 4, 8] ## so many times as fast

func next*(speed: MatchSpeed): MatchSpeed =
  ## The next one up. After the fastest comes the first again.
  if speed == high(MatchSpeed): low(MatchSpeed) else: succ(speed)

func faster*(speed: MatchSpeed): MatchSpeed =
  if speed == high(MatchSpeed): speed else: succ(speed)

func slower*(speed: MatchSpeed): MatchSpeed =
  if speed == low(MatchSpeed): speed else: pred(speed)

func next*(touch: TouchInput): TouchInput =
  if touch == high(TouchInput): low(TouchInput) else: succ(touch)

func skillScale*(preferences: set[Preference]): SkillScale =
  if skillColors notin preferences: noScale
  elif cyanSkills in preferences: redToCyan
  else: redToGreen

func change*(preferences: var set[Preference]; preference: Preference;
             sounds: set[Preference]) =
  ## Turn something on or off. Two of them have another choice in between: the colors of skills, and
  ## the comments if what is extra is one of the sounds.
  let further = case preference
    of skillColors: some(cyanSkills)
    of spokenComments: some(extraComments)
    else: none(Preference)
  if further.isSome:
    if preference in preferences and further.get in {cyanSkills} + sounds - preferences:
      preferences.incl further.get
      return
    preferences.excl further.get
  if preference in preferences: preferences.excl preference else: preferences.incl preference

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
    preferences*: set[Preference] = {skillColors}
    matchSpeed*: MatchSpeed ## which the player can also change during a match
    touch*: TouchInput
    crt*: CrtSettings
    photos*: string ## the name of the collection behind the pages; another one if it is not there
    choices*: set[GameChoice] ## for the next new game
    window*: Option[WindowSettings] ## none before it has been closed for the first time
