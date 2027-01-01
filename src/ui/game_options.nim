## The pages of what the player can decide: about a game, before it begins, and about the program.

import std/options
import ../sim/games
import controls, languages, menus, page, page_parts, preferences, wording

# --- Sections ---
# What the player can decide has a tab for each part of the program, and so have the controls and
# the data that were imported.

type
  OptionsSection* = enum
    newGamesSection = "New Games", matchesSection = "Matches", newsSection = "News"
    displaySection = "Display", controlsSection = "Controls", dataSection = "Imported Data"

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
    payRisesOption, playerCountOption, speedOption, crowdOption, commentsOption, speechOption,
    screenOption, ambientOption, photosOption, crtOption, skillsOption, countriesOption
  OptionsView* = object
    ## All that these pages tell.
    settings*: Settings
    choices*: set[GameChoice] ## of the game, or for new ones
    isInGame*: bool ## Has the game begun, so that they cannot be changed any more?
    sounds*: FoundSounds ## Only those can be turned on that there are.
    photos*: string ## the name of those behind the pages, or "" if the player has none
    comments*: string ## the same for what is written during a match
    window*: WindowState
  OptionText = object
    name, explanation, value: string
    isFixed: bool ## It can only be read.
    hasArrows: bool ## There are more than two choices, so that a click can lead two ways.

const
  optionsOf: array[OptionsSection, set[GameOption]] = [
    newGamesSection: {payRisesOption, playerCountOption},
    matchesSection: {speedOption, crowdOption, commentsOption, speechOption},
    newsSection: {countriesOption},
    displaySection: {screenOption, ambientOption, photosOption, crtOption, skillsOption},
    controlsSection: {}, dataSection: {}]
  optionsArea = area(32, 98, 576, 341)
  optionsGap = 6
  mostSpare = 20 ## below the text of an option, if there is so much room
  (headHeight, textGap, lineHeight, margin) = (28, 3, 19, 7)
  valueWidth = 130
  besideValue = 8 ## at least, between the text of a button and its sides or arrows

func describe(choice: GameChoice; view: OptionsView): OptionText =
  let isTaken = choice in view.choices
  result = case choice
    of fullBonuses: OptionText(
      name: tr"Pay rises after success",
      value: if isTaken: tr("Full", context = "pay rises")
             else: tr("Original", context = "pay rises"),
      explanation: tr("Some contracts promise a rise for a trophy or a promotion. In the " &
        "original it is £100 a week, except for domestic cups. Full rises follow the standard " &
        "of the competition: up to £4,000 a week for the English title, but never more than " &
        "three times the wage. That makes the game harder."))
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

func orMissing(sounds: OptionText; areThere: bool): OptionText =
  ## An option about sounds. They need an older version of the game.
  if areThere: return sounds
  OptionText(name: sounds.name, value: onOrOff(false), isFixed: true,
    explanation: tr("Needs Championship Manager 2, 95/96 or 96/97. Add it with <{button}>.",
                    button = importDataItem.trName))

func describeComments(used: string): OptionText =
  ## Where what is written during a match comes from.
  OptionText(name: tr"Written commentary", isFixed: used == "",
    value: if used == "": "ChampyToo" else: used,
    explanation: if used == "": tr("Add the commentary of a CM2 version with <{button}>.",
                                   button = importDataItem.trName)
                 else: tr("Use the commentary from your preferred CM2 version. Spoken " &
                          "commentary follows its language, if you have it."))

func describePhotos(used: string): OptionText =
  ## The same for the photos behind the pages.
  OptionText(name: tr"Background photos", isFixed: used == "",
    value: if used == "": tr("None", context = "background photos") else: used,
    explanation: if used == "": tr("Add the photos of a CM2 version with <{button}>.",
                                   button = importDataItem.trName)
                 else: tr"Use the photos from your preferred CM2 version.")

func describe(option: GameOption; view: OptionsView): OptionText =
  case option
  of payRisesOption: fullBonuses.describe(view)
  of playerCountOption: allPlayers.describe(view)
  of speedOption: OptionText(
    name: tr"Match speed", value: view.settings.matchSpeed.trName, hasArrows: true,
    explanation: tr"During a match, the space bar changes it, or Select on a controller.")
  of commentsOption: view.comments.describeComments
  of crowdOption: OptionText(
    name: tr"Crowd and referee sounds", value: onOrOff(crowdSounds in view.settings.preferences),
    explanation: tr"In faster matches, only the murmur of the crowd can be heard.")
    .orMissing(areThere = view.sounds.hasCrowd)
  of speechOption: OptionText(
    name: tr"Spoken commentary", value: view.settings.commentary.trName,
    hasArrows: view.sounds.commentaries.len > 2,
    explanation: tr("Only heard at normal match speed. Extra includes commentary that was " &
                    "recorded but never used in the original."))
    .orMissing(areThere = view.sounds.commentaries.len > 1)
  of screenOption: OptionText(
    name: tr"Full screen", value: onOrOff(view.window.fillsScreen),
    isFixed: not view.window.canLeaveScreen,
    explanation: if view.window.canLeaveScreen: tr"F11 on the keyboard changes it at any time."
                 else: tr"On this device the game always fills the screen.")
  of ambientOption: OptionText(
    name: tr"Ambient mode", value: onOrOff(blackBars notin view.settings.preferences),
    explanation: tr("On screens which aren't 4:3, fills the black bars around the image with a " &
      "blurred copy."))
  of photosOption: view.photos.describePhotos
  of crtOption: OptionText(
    name: tr"CRT effects", isFixed: not view.window.canShowCrt,
    value: (if view.window.canShowCrt: view.settings.crt.look else: noLook).trName,
    explanation: if view.window.canShowCrt: tr"Render the game the way a 1997 monitor would."
                 else: tr"Needs a graphics card with Metal, Vulkan or DirectX 12.")
  of skillsOption: OptionText(
    name: tr"Color-coded player skills", value: view.settings.skillScale.trName, hasArrows: true,
    explanation: tr"From poor skills to good ones. Cyan helps with red-green color blindness.")
  of countriesOption: OptionText(
    name: tr"National team hears of bids",
    value: onOrOff(quietCountries notin view.settings.preferences),
    explanation: tr"As the manager of a country, hear of bids for the players on its shortlist.")

func leastHeight(lettering: Lettering; text: OptionText): int =
  ## How high the box of an option has to be.
  let rows = lettering.countRows(text.explanation, medium, optionsArea.inside(margin).width)
  margin + headHeight + textGap + rows * lineHeight

func addOption(page: var Page; place: Area; text: OptionText; target: int) =
  ## A box with an option and its button. The button is wider if its text needs that, but leaves
  ## half of the box to the name.
  page.addShade(place)
  let inner = place.inside(margin)
  let beside = besideValue + (if text.hasArrows: roomOfArrow else: 0)
  let width = clamp(page.lettering.width(text.value, medium) + 2 * beside, valueWidth,
                    inner.width div 2)
  page.writeLeft(area(inner.x, inner.y, inner.width - width, headHeight), text.name,
                 style(large, softYellow))
  let button = area(inner.x + inner.width - width, inner.y, width, headHeight)
  page.addButton(button, [text.value], if text.isFixed: none(int) else: some(target),
                 style(medium, silver), box(if text.isFixed: gray else: darkBlue))
  if text.hasArrows: page.addArrows(button, darkBlue, lighter = 4)
  let words = area(inner.x, inner.y + headHeight + textGap, inner.width, lineHeight)
  page.addParagraphs(words, text.explanation, style(medium, silver),
                     mostRows = (place.y + place.height - words.y) div lineHeight)

func optionsPage*(lettering: Lettering; game: Game; section: OptionsSection;
                  view: OptionsView): Page =
  ## The options of a section. The target of each is its place among all of them. Raises an error if
  ## there are so many that their texts do not fit.
  result = newPage(lettering)
  result.addTitle(optionsTitle())
  result.addToday(game)
  var spare = optionsArea.height + optionsGap
  for option in optionsOf[section]:
    spare -= lettering.leastHeight(option.describe(view)) + optionsGap
  if spare < 0 and not isTranslated(): # A translation gets smaller letters.
    raise newException(ValueError, "the page has too many options")
  var place = optionsArea
  for option in optionsOf[section]:
    let text = option.describe(view)
    place.height = lettering.leastHeight(text) + min(mostSpare, spare div optionsOf[section].len)
    result.addOption(place, text, ord(option))
    place.y += place.height + optionsGap
  let first = if result.targets.len > 0: result.targets[0].number else: doneTarget
  result.addSections(section.optionsSections(view.isInGame))
  result.addDone
  result.opening.start = some(first)

func collectionsView(title, subtitle: string; names: seq[string]; current: string): PickView =
  ## The names of all collections of a kind.
  result = PickView(title: title, subtitle: subtitle, advice: adviceToImport())
  for name in names:
    let isUsed = name == current
    result.rows.add PickRow(name: name, isMarked: isUsed, note: if isUsed: tr"In Use" else: "")

func commentsView*(comments: seq[string]; current: string): PickView =
  collectionsView(tr"Written Commentary", tr"Choose the Commentary for Matches", comments, current)

func photosView*(photos: seq[string]; current: string; fades: bool): PickView =
  ## Below the photos it says whether the screen goes dark between two of them.
  result = collectionsView(tr"Background Photos", tr"Choose the Photos behind the Pages", photos,
                           current)
  result.rows.add PickRow(name: tr"Fade between photos, as in the original",
                          note: onOrOff(fades))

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
