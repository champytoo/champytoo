## The pages of what the player can decide: about a game, before it begins, and about the program.

import std/options
import ../sim/games
import controls, languages, menus, page, page_parts, preferences

# --- Sections ---
# What the player can decide has a tab for each part of the program, and so have the controls and
# the data that were imported.

type
  OptionsSection* = enum
    newGamesSection = "New Games", matchesSection = "Matches", displaySection = "Display"
    controlsSection = "Controls", dataSection = "Imported Data"

const firstSectionTarget = 60

func optionsTitle*(): string = tr"Game Options"

func targetOf*(section: OptionsSection): int = firstSectionTarget + ord(section)

func sectionOf*(target: int): Option[OptionsSection] =
  ## Whose tab has this number, or none if it is another button.
  OptionsSection.numbered(target - firstSectionTarget)

func nameOf(section: OptionsSection; isInGame: bool): string =
  ## What was decided about a game can only be read in it.
  if section == newGamesSection and isInGame: tr"This Game" else: section.trName

func optionsSections*(shown: OptionsSection; isInGame: bool): Sections =
  result.shown = shown.targetOf
  for section in OptionsSection:
    result.tabs.add (section.targetOf, @[section.nameOf(isInGame)])

# --- Options ---
# To add an option, give it a name here and a section below. Then the compiler asks for its texts,
# and for what a click on it does (in `play/menus/game_options.nim`).

type
  GameOption* = enum
    payRisesOption, playerCountOption, speedOption, crowdOption, commentsOption, screenOption,
    photosOption, crtOption, skillsOption
  OptionsView* = object
    ## All that these pages tell.
    settings*: Settings
    choices*: set[GameChoice] ## of the game, or for new ones
    isInGame*: bool ## Has the game begun, so that they cannot be changed any more?
    sounds*: set[Preference] ## Only those can be turned on that there are.
    canShowCrt*: bool ## Can the graphics card do that?
    canLeaveScreen*: bool ## Can the game have a window?
    fillsScreen*: bool
  OptionText = object
    name, explanation, value: string
    isFixed: bool ## It can only be read.

const
  optionsOf: array[OptionsSection, set[GameOption]] = [
    newGamesSection: {payRisesOption, playerCountOption},
    matchesSection: {speedOption, crowdOption, commentsOption},
    displaySection: {screenOption, photosOption, crtOption, skillsOption},
    controlsSection: {}, dataSection: {}]
  optionsArea = area(32, 101, 576, 337)
  optionsGap = 6
  mostHeight = 126 ## of an option
  (headHeight, textGap, lineHeight, margin) = (28, 8, 19, 8)
  valueWidth = 130
  besideValue = 8 ## at least, between the text of a button and its sides

func onOrOff(isOn: bool): string =
  if isOn: tr("On", context = "an option") else: tr("Off", context = "an option")

func describe(choice: GameChoice; view: OptionsView): OptionText =
  let isTaken = choice in view.choices
  result = case choice
    of fullBonuses: OptionText(
      name: tr"Pay rises after success",
      value: if isTaken: tr("Full", context = "pay rises")
             else: tr("Original", context = "pay rises"),
      explanation: tr("Some contracts promise a rise for a trophy or a promotion. In the " &
        "original it is always £100 a week. Full rises follow the standard of the competition: " &
        "up to £4,000 a week for the English title, but never more than three times the wage. " &
        "That makes the game harder."))
    of allPlayers: OptionText(
      name: tr"Player count",
      value: if isTaken: tr("All", context = "player count")
             else: tr("Original", context = "player count"),
      explanation: tr("Original: a game only has the players who matter most for its leagues. " &
        "All: it has every player in the database. With the database of 97/98, Original means up " &
        "to 5,000 players with one league, 9,900 with three, 14,800 with five and 16,600 with " &
        "all nine. All means 19,300."))
  result.isFixed = view.isInGame
  result.explanation.add " "
  result.explanation.add (if view.isInGame: tr"This was decided before the game began."
                          else: tr"This is for new games only.")

func describe(sound: Preference; name, explanation: string; view: OptionsView): OptionText =
  ## A kind of sounds, which needs an older version of the game.
  result = OptionText(name: name, explanation: explanation,
                      value: onOrOff(sound in view.settings.preferences * view.sounds),
                      isFixed: sound notin view.sounds)
  if result.isFixed:
    result.explanation = tr("Needs Championship Manager 2, 95/96 or 96/97. Add it with <{button}>.",
                            button = importDataItem.trName)
  elif sound == spokenComments and sound in view.settings.preferences:
    result.value = if extraComments in view.settings.preferences:
                     tr("Extra", context = "spoken commentary")
                   else: tr("Original", context = "spoken commentary")

func describe(option: GameOption; view: OptionsView): OptionText =
  case option
  of payRisesOption: fullBonuses.describe(view)
  of playerCountOption: allPlayers.describe(view)
  of speedOption: OptionText(
    name: tr"Match speed", value: view.settings.matchSpeed.trName,
    explanation: tr"During a match, the space bar changes it, or Select on a controller.")
  of crowdOption: crowdSounds.describe(
    tr"Crowd and referee sounds",
    tr"In faster matches, only the murmur of the crowd can be heard.", view)
  of commentsOption: spokenComments.describe(
    tr"Spoken commentary",
    tr("Only heard at normal match speed. Extra includes commentary that was " &
       "recorded but never used in the original."), view)
  of screenOption: OptionText(
    name: tr"Full screen", value: onOrOff(view.fillsScreen), isFixed: not view.canLeaveScreen,
    explanation: if view.canLeaveScreen: tr"F11 on the keyboard changes it at any time."
                 else: tr"On this device the game always fills the screen.")
  of photosOption: OptionText(
    name: tr"Background photos", value: tr("Change", context = "a button"),
    explanation: tr"Use the photos from your preferred CM2 version.")
  of crtOption: OptionText(
    name: tr"CRT effects", isFixed: not view.canShowCrt,
    value: (if view.canShowCrt: view.settings.crt.look else: noLook).trName,
    explanation: if view.canShowCrt: tr"Render the game the way a 1997 monitor would."
                 else: tr"Needs a graphics card with Metal, Vulkan or DirectX 12.")
  of skillsOption: OptionText(
    name: tr"Color-coded player skills",
    value: onOrOff(skillColors in view.settings.preferences),
    explanation: tr"From red for poor skills, through orange and yellow, to green for the best.")

func addOption(page: var Page; place: Area; text: OptionText; target: int) =
  ## A box with an option and its button. The button is wider if its text needs that. Raises an
  ## error if there are so many boxes that the text does not fit into this one.
  page.addShade(place)
  let inner = place.inside(margin)
  let width = max(valueWidth, page.lettering.width(text.value, medium) + 2 * besideValue)
  page.writeLeft(area(inner.x, inner.y, inner.width - width, headHeight), text.name,
                 style(large, softYellow))
  page.addButton(area(inner.x + inner.width - width, inner.y, width, headHeight), [text.value],
                 if text.isFixed: none(int) else: some(target), style(medium, silver),
                 box(if text.isFixed: gray else: darkBlue))
  let words = area(inner.x, inner.y + headHeight + textGap, inner.width, lineHeight)
  let room = (place.y + place.height - words.y) div lineHeight
  if page.addParagraphs(words, text.explanation, style(medium, silver), room) > room and
      not isTranslated():
    raise newException(ValueError, "the page has too many options, there is no room for " &
      text.name)

func optionsPage*(lettering: Lettering; game: Game; section: OptionsSection;
                  view: OptionsView): Page =
  ## The options of a section. The target of each is its place among all of them.
  result = newPage(lettering)
  result.addTitle(optionsTitle())
  result.addToday(game)
  let count = optionsOf[section].len
  let height = min(mostHeight, (optionsArea.height + optionsGap) div count - optionsGap)
  var place = area(optionsArea.x, optionsArea.y, optionsArea.width, height)
  for option in optionsOf[section]:
    result.addOption(place, option.describe(view), ord(option))
    place.y += height + optionsGap
  let first = if result.targets.len > 0: result.targets[0].number else: doneTarget
  result.addSections(section.optionsSections(view.isInGame))
  result.addDone
  result.opening.start = some(first)

func photosView*(photos: seq[string]; current: string; fades: bool): PickView =
  ## The names of the collections, and below them whether the screen goes dark between two photos.
  result = PickView(title: tr"Background Photos", subtitle: tr"Choose the Photos behind the Pages",
                    advice: adviceToImport())
  for name in photos:
    let isShown = name == current
    result.rows.add PickRow(name: name, isMarked: isShown, note: if isShown: tr"In Use" else: "")
  result.rows.add PickRow(name: tr"Fade between photos, as in the original",
                          note: if fades: tr("On", context = "an option")
                                else: tr("Off", context = "an option"))

# --- The look of a CRT ---
# A page of its own, on which the player sees at once what each click does.

const
  firstEffectTarget = 10 ## Those before are of the looks.
  levels = ord(high(EffectLevel)) + 1
  lookArea = area(32, 58, 576, 42)
  effectsArea = area(32, 108, 576, 326)
  (textWeight, buttonsWeight) = (5, 4)

func targetOf*(look: CrtLook): int = ord(look)

func targetOf*(effect: CrtEffect; level: EffectLevel): int =
  firstEffectTarget + ord(effect) * levels + ord(level)

func choose*(settings: var CrtSettings; number: int) =
  ## The player has clicked this target.
  if number < firstEffectTarget: settings.look = CrtLook.clicked(number)
  else:
    let place = number - firstEffectTarget
    settings.custom[CrtEffect.numbered(place div levels).get] =
      EffectLevel.numbered(place mod levels).get

func describe(effect: CrtEffect): string =
  case effect
  of scanlines: tr"Adds a grid of dark horizontal lines."
  of phosphorDots: tr"Adds a visible mesh of red, green and blue dots."
  of glow: tr"Lets bright things shine on what is around them."
  of monitorColors: tr"Makes colors darker and stronger."
  of highlights: tr"Makes the brightest colors stand out more."
  of softness: tr"Lets pixels run into each other a little."

func addRow(page: var Page; row: Area; name, explanation: string; buttons: seq[BarButton]) =
  ## The name of a choice, its explanation if it has one, and a button for each possibility.
  let columns = row.inside(margin).columns([textWeight, buttonsWeight])
  let lines = columns[0].rows(if explanation == "": 1 else: 2)
  page.writeLeft(lines[0], name, style(medium, softYellow))
  if explanation != "": page.writeLeft(lines[1], explanation, style(small, silver))
  page.addBar(columns[1], buttons)

func crtPage*(lettering: Lettering; game: Game; settings: CrtSettings; isSoftScreen: bool): Page =
  ## The effects of a look are always shown, but only those of the player's own can be changed.
  result = newPage(lettering)
  result.addTitle(tr"CRT Effects")
  result.addToday(game)
  result.addShade(lookArea)
  var looks: seq[BarButton]
  for look in CrtLook:
    looks.add tabButton(look.targetOf, @[look.trName], isShown = look == settings.look, small)
  result.addRow(lookArea, tr"Preset", "", looks)
  result.addShade(effectsArea)
  let rows = effectsArea.rows(ord(high(CrtEffect)) + 1)
  for effect, shown in settings.effects(isSoftScreen):
    var buttons: seq[BarButton]
    for level in EffectLevel:
      var button = tabButton(effect.targetOf(level), @[level.trName], isShown = level == shown,
                             small)
      if settings.look != customLook:
        button.number = none(int)
        if level != shown: button.color = lightGray
      buttons.add button
    result.addRow(rows[ord(effect)], effect.trName, effect.describe, buttons)
  result.addDone
  result.opening.start = some(settings.look.targetOf)
